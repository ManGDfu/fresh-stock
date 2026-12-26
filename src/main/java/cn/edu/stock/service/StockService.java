package cn.edu.stock.service;

import cn.edu.stock.util.Database;
import cn.edu.stock.dao.*;
import static cn.edu.stock.dao.Sql.*;
import static cn.edu.stock.dao.DocumentDao.*;
import java.math.BigDecimal;
import java.sql.*;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** 草稿创建、取消和过账。库存增减与单据状态在同一数据库事务内完成。 */
public class StockService {
    public record Line(long batchId,long locationId,BigDecimal quantity,long target) { }
    private record PostingLine(long inventoryId,BigDecimal quantity,LocalDate expiry,boolean itemEnabled,boolean locationEnabled,long target,BigDecimal book,BigDecimal actual,long batch,long location) { }
    public long create(String type,String remark,long operator,List<Line> lines,long edit,int revision,boolean admin)throws SQLException{
        if(type==null||!List.of("IN","OUT","LOSS","MOVE","COUNT","RETURN").contains(type))throw new IllegalArgumentException("单据类型无效。");
        if(lines.isEmpty()||lines.size()>30)throw new IllegalArgumentException("每张单据应包含1至30行。");
        if(remark!=null&&remark.length()>200)throw new IllegalArgumentException("备注不能超过200字。");
        if(List.of("LOSS","COUNT","RETURN").contains(type)&&(remark==null||remark.isBlank()))throw new IllegalArgumentException("请填写损耗、盘点或退货原因。");
        try(Connection c=Database.connect()){
            c.setAutoCommit(false);
            try{
                long documentId;
                if(edit>0){
                    documentId=edit;
                    try(PreparedStatement u=c.prepareStatement("UPDATE dbo.stock_document SET document_type=?,remark=?,revision=revision+1,status='DRAFT',reviewer_id=NULL,submitted_at=NULL,reviewed_at=NULL,rejection=NULL WHERE document_id=? AND status IN ('DRAFT','REJECTED') AND NOT EXISTS(SELECT 1 FROM dbo.count_task t WHERE t.document_id=stock_document.document_id) AND revision=? AND (operator_id=? OR ?=1)")){
                        u.setString(1,type);u.setString(2,remark);u.setLong(3,edit);u.setInt(4,revision);u.setLong(5,operator);u.setBoolean(6,admin);
                        if(u.executeUpdate()!=1)throw new IllegalArgumentException("草稿已变化或无编辑权限，请重新打开。");
                    }
                    try(PreparedStatement del=c.prepareStatement("DELETE FROM dbo.stock_document_line WHERE document_id=?")){
                        del.setLong(1,edit);del.executeUpdate();
                    }
                }else{
                String no=type+"-"+UUID.randomUUID().toString().replace("-","").substring(0,20).toUpperCase();
                try(PreparedStatement s=c.prepareStatement("INSERT INTO dbo.stock_document(document_no,document_type,operator_id,remark) VALUES(?,?,?,?)",Statement.RETURN_GENERATED_KEYS)){
                    s.setString(1,no);s.setString(2,type);s.setLong(3,operator);s.setString(4,remark);
                    s.executeUpdate();try(ResultSet r=s.getGeneratedKeys()){r.next();documentId=r.getLong(1);}
                }
                }
                Map<Long,Long> targets=new LinkedHashMap<>();
                Map<Long,BigDecimal> merged=new LinkedHashMap<>();
                for(Line line:lines){
                    if(line.batchId()<=0||line.locationId()<=0||line.quantity()==null||line.quantity().signum()<0 || (line.quantity().signum()==0 && !type.equals("COUNT"))
                        ||line.quantity().scale()>3||line.quantity().precision()-line.quantity().scale()>9)
                        throw new IllegalArgumentException("批次、库位或数量无效；数量最多9位整数和3位小数。");
                    checkMaster(c,line.batchId(),line.locationId(),List.of("IN","RETURN").contains(type));
                    long inventoryId=inventoryId(c,line.batchId(),line.locationId());
                    if(type.equals("MOVE")){
                        if(line.target()==line.locationId())throw new IllegalArgumentException("调出和调入库位不能相同。");
                        checkMaster(c,line.batchId(),line.target(),true);
                        targets.put(inventoryId,inventoryId(c,line.batchId(),line.target()));
                    }
                    if(merged.containsKey(inventoryId)&&List.of("MOVE","COUNT").contains(type))throw new IllegalArgumentException("同一批次和来源库位只能填写一次。");
                    BigDecimal total=merged.getOrDefault(inventoryId,BigDecimal.ZERO).add(line.quantity());
                    if(total.precision()-total.scale()>9)throw new IllegalArgumentException("同一批次与库位的合计数量超过允许范围。");
                    merged.put(inventoryId,total);
                }
                for(Map.Entry<Long,BigDecimal> line:merged.entrySet()){
                    try(PreparedStatement s=c.prepareStatement("INSERT INTO dbo.stock_document_line(document_id,inventory_id,quantity,target_id,book_qty,actual_qty) VALUES(?,?,?,?,?,?)")){
                        s.setLong(1,documentId);s.setLong(2,line.getKey());BigDecimal actual=type.equals("COUNT")?line.getValue():null;
                        BigDecimal book=actual==null?null:balance(c,line.getKey());
                        BigDecimal qty=actual==null?line.getValue():actual.subtract(book).abs();
                        if(qty.signum()==0)throw new IllegalArgumentException("账实相符，请移除无差异行。");
                        s.setBigDecimal(3,qty);s.setObject(4,targets.get(line.getKey()));s.setBigDecimal(5,book);s.setBigDecimal(6,actual);s.executeUpdate();
                    }
                }
                c.commit();return documentId;
            }catch(Exception e){c.rollback();if(e instanceof SQLException sql)throw sql;if(e instanceof RuntimeException runtime)throw runtime;throw new SQLException(e);}
        }
    }
    public void post(long id,long actor,int revision,boolean admin)throws SQLException{
        try(Connection c=Database.connect()){
            c.setAutoCommit(false);
            try{
                String type;
                try(PreparedStatement s=c.prepareStatement("SELECT document_type,status,revision,operator_id FROM dbo.stock_document WITH (UPDLOCK,HOLDLOCK) WHERE document_id=?")){
                    s.setLong(1,id);try(ResultSet r=s.executeQuery()){
                        if(!r.next())throw new IllegalArgumentException("单据不存在。");
                        type=r.getString(1);
                        if(revision!=r.getInt(3))throw new IllegalArgumentException("草稿已修改，请重新核对。");
                        if(!admin&&actor!=r.getLong(4))throw new IllegalArgumentException("只能过账自己的普通单据。");
                        if(restricted(type)&&!admin)throw new IllegalArgumentException("该单据需要管理员审核过账。");
                        if(!(restricted(type)?"PENDING":"DRAFT").equals(r.getString(2)))throw new IllegalArgumentException("当前状态不能过账。");
                    }
                }
                String sql="SELECT l.inventory_id,l.quantity,b.expiry_date,it.enabled,loc.enabled,l.target_id,l.book_qty,l.actual_qty,i.batch_id,i.location_id FROM dbo.stock_document_line l "
                    +"JOIN dbo.inventory i ON i.inventory_id=l.inventory_id JOIN dbo.item_batch b ON b.batch_id=i.batch_id "
                    +"JOIN dbo.item it ON it.item_id=b.item_id JOIN dbo.location loc ON loc.location_id=i.location_id "
                    +"WHERE l.document_id=? ORDER BY l.inventory_id";
                List<PostingLine> postingLines=new java.util.ArrayList<>();
                try(PreparedStatement s=c.prepareStatement(sql)){
                    s.setLong(1,id);try(ResultSet r=s.executeQuery()){
                        while(r.next())postingLines.add(new PostingLine(r.getLong(1),r.getBigDecimal(2),
                            r.getDate(3).toLocalDate(),r.getBoolean(4),r.getBoolean(5),r.getLong(6),r.getBigDecimal(7),r.getBigDecimal(8),r.getLong(9),r.getLong(10)));
                    }
                }
                if(postingLines.isEmpty())throw new IllegalArgumentException("空单据不能过账。");
                for(PostingLine line:postingLines){
                    
                    if(!line.itemEnabled()||!line.locationEnabled())throw new IllegalArgumentException("商品或库位已停用，单据未过账。");
                    if("OUT".equals(type)&&line.expiry().isBefore(LocalDate.now()))
                        throw new IllegalArgumentException("普通出库不能使用已过期批次，请使用损耗出库。");
                    boolean add=type.equals("IN")||type.equals("RETURN");
                    if(type.equals("COUNT")){
                        if(line.book()==null||line.actual()==null||balance(c,line.inventoryId()).compareTo(line.book())!=0)
                            throw new IllegalArgumentException("盘点期间库存发生变化，请重新盘点并编辑草稿。");
                        add=line.actual().compareTo(line.book())>0;
                    }
                    if(add&&balance(c,line.inventoryId()).add(line.quantity()).compareTo(new BigDecimal("999999999.999"))>0)
                        throw new IllegalArgumentException("过账后库存超过允许范围。");
                    checkMaster(c,line.batch(),line.location(),add);
                    if(type.equals("MOVE")){
                        try(PreparedStatement t=c.prepareStatement("SELECT location_id FROM dbo.inventory WHERE inventory_id=? AND batch_id=?")){
                            t.setLong(1,line.target());t.setLong(2,line.batch());
                            try(ResultSet dest=t.executeQuery()){
                                if(!dest.next()||line.target()==line.inventoryId())throw new IllegalArgumentException("调入库位无效。");
                                checkMaster(c,line.batch(),dest.getLong(1),true);
                            }
                        }
                        try(PreparedStatement t=c.prepareStatement("UPDATE dbo.inventory SET quantity=quantity+? WHERE inventory_id=?")){
                            t.setBigDecimal(1,line.quantity());t.setLong(2,line.target());
                            if(t.executeUpdate()!=1)throw new IllegalArgumentException("调入失败。");
                        }
                    }
                    String update=add?"UPDATE dbo.inventory SET quantity=quantity+? WHERE inventory_id=?"
                        :"UPDATE dbo.inventory SET quantity=quantity-? WHERE inventory_id=? AND quantity>=?";
                    try(PreparedStatement u=c.prepareStatement(update)){
                        u.setBigDecimal(1,line.quantity());u.setLong(2,line.inventoryId());
                        if(!add)u.setBigDecimal(3,line.quantity());
                        if(u.executeUpdate()!=1)throw new IllegalArgumentException("库存不足或库位不存在，单据未过账。");
                    }
                }
                try(PreparedStatement s=c.prepareStatement("UPDATE dbo.stock_document SET status='POSTED',reviewer_id=?,occurred_at=SYSDATETIME(),reviewed_at=SYSDATETIME(),revision=revision+1 WHERE document_id=? AND status IN ('DRAFT','PENDING')")){
                    s.setLong(1,actor);s.setLong(2,id);if(s.executeUpdate()!=1)throw new IllegalArgumentException("单据状态已变化，请刷新。");
                }
                update(c,"EXEC dbo.sync_risks");
                c.commit();
            }catch(Exception e){c.rollback();if(e instanceof SQLException sql)throw sql;if(e instanceof RuntimeException runtime)throw runtime;throw new SQLException(e);}
        }
    }
    public void submit(long id,long actor,int version,boolean admin)throws SQLException{
        try(Connection c=Database.connect()){
            int n=update(c,"UPDATE dbo.stock_document SET status='PENDING',submitted_at=SYSDATETIME(),revision=revision+1 WHERE document_id=? AND status='DRAFT' AND revision=? AND (operator_id=? OR ?=1) AND document_type IN ('COUNT','RETURN','LOSS','MOVE')",id,version,actor,admin);
            if(n!=1)throw new IllegalArgumentException("单据已变化或无权提交。");
        }
    }
    public void reject(long id,long actor,int version,boolean admin,String why)throws SQLException{
        requireReason(admin,why);
        try(Connection c=Database.connect()){
            if(update(c,"UPDATE dbo.stock_document SET status='REJECTED',reviewed_at=SYSDATETIME(),reviewer_id=?,rejection=?,revision=revision+1 WHERE document_id=? AND status='PENDING' AND revision=?",actor,why,id,version)!=1)
                throw new IllegalArgumentException("单据已处理。");
        }
    }
    private static void requireReason(boolean admin,String why){
        if(!admin||why==null||why.isBlank()||why.length()>200)throw new IllegalArgumentException("仅管理员可执行，请填写1至200字原因。");
    }
    public long reverse(long id,long actor,boolean admin,String why)throws SQLException{
        requireReason(admin,why);
        return transaction(c->{
            Row orig=one(c,"SELECT status,document_type FROM dbo.stock_document WITH(UPDLOCK,HOLDLOCK) WHERE document_id=?",id);
            if(!orig.is("status","POSTED")||orig.is("document_type","REVERSAL")||!list(c,"SELECT document_id FROM dbo.stock_document WHERE reversed_id=?",id).isEmpty())
                throw new IllegalArgumentException("只能冲销未被红冲的已过账原单一次。");
            long rid=insert(c,"INSERT dbo.stock_document(document_no,document_type,operator_id,remark,reviewer_id,status,reversed_id,reviewed_at) VALUES(?,'REVERSAL',?,?,?,'POSTED',?,SYSDATETIME())","RC-"+UUID.randomUUID(),actor,why,actor,id);
            var lines=list(c,"SELECT inventory_id,SUM(delta) delta FROM dbo.stock_flow WHERE document_id=? GROUP BY inventory_id HAVING SUM(delta)<>0 ORDER BY inventory_id",id);
            if(lines.isEmpty())throw new IllegalArgumentException("该单据没有可冲销的净变动。");
            for(Row r:lines){
                long inv=r.id("inventory_id");
                BigDecimal before=balance(c,inv),delta=r.num("delta"),after=before.subtract(delta);
                if(after.signum()<0||after.precision()-after.scale()>9)throw new IllegalArgumentException("冲销后库存越界，请先核对后续流水。");
                if(!list(c,"SELECT d.document_id FROM dbo.stock_document d JOIN dbo.stock_flow f ON d.document_id=f.document_id JOIN dbo.stock_document o ON o.document_id=? WHERE f.inventory_id=? AND d.status='POSTED' AND d.document_type='COUNT' AND (d.occurred_at>o.occurred_at OR (d.occurred_at=o.occurred_at AND d.document_id>o.document_id))",id,inv).isEmpty())throw new IllegalArgumentException("已有后续盘点，请重新盘点调整。");
                update(c,"INSERT dbo.stock_document_line(document_id,inventory_id,quantity,book_qty,actual_qty) VALUES(?,?,?,?,?)",rid,inv,delta.abs(),before,after);
                update(c,"UPDATE dbo.inventory SET quantity=? WHERE inventory_id=?",after,inv);
            }
            update(c,"EXEC dbo.sync_risks");
            return rid;
        });
    }
    public void cancel(long id,long actor,int revision,boolean admin)throws SQLException{
        try(Connection c=Database.connect();PreparedStatement s=c.prepareStatement(
            "UPDATE dbo.stock_document SET status='CANCELLED',revision=revision+1 WHERE document_id=? AND status IN ('DRAFT','REJECTED') AND revision=? AND (operator_id=? OR ?=1)")){
            s.setLong(1,id);s.setInt(2,revision);s.setLong(3,actor);s.setBoolean(4,admin);if(s.executeUpdate()!=1)throw new IllegalArgumentException("草稿已变更或无权取消，请重新核对。");
        }
    }
    public static boolean restricted(String type){return List.of("LOSS","MOVE","COUNT","RETURN").contains(type);}
}

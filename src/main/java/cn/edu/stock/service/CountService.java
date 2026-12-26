package cn.edu.stock.service;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

public class CountService {
    public long create(long user,long wh,long zone,long sku)throws SQLException{
        return transaction(c->{
            var records=list(c,"""
              SELECT v.inventory_id,v.quantity,w.warehouse_name,z.zone_name,i.item_name
              FROM dbo.inventory v JOIN dbo.item_batch b ON v.batch_id=b.batch_id JOIN dbo.item i ON i.item_id=b.item_id
              JOIN dbo.location l ON v.location_id=l.location_id JOIN dbo.warehouse_zone z ON z.zone_id=l.zone_id
              JOIN dbo.warehouse w ON z.warehouse_id=w.warehouse_id
              WHERE v.quantity>0 AND (?=0 OR w.warehouse_id=?) AND (?=0 OR z.zone_id=?) AND (?=0 OR i.item_id=?)
              """,wh,wh,zone,zone,sku,sku);
            if(records.isEmpty())throw new IllegalArgumentException("当前范围没有在库记录。");
            var first=records.get(0);
            String name=(wh==0&&zone==0?"全部仓库":first.str("warehouse_name"))+(zone==0?"":" / "+first.str("zone_name"))+(sku==0?"":" / "+first.str("item_name"));
            long id=insert(c,"INSERT dbo.count_task(owner_id,scope_name) VALUES(?,?)",user,name);
            for(Row row:records)update(c,"INSERT dbo.count_line(task_id,inventory_id,book) VALUES(?,?,?)",id,row.id("inventory_id"),row.num("quantity"));
            return id;
        });
    }
    public void finish(long task,long user,boolean admin,String action,String note,Map<String,String[]> params)throws SQLException{
        transaction(c->{
            Row t=one(c,"SELECT t.*,d.status FROM dbo.count_task t WITH(UPDLOCK,HOLDLOCK) LEFT JOIN dbo.stock_document d ON t.document_id=d.document_id WHERE t.task_id=? AND t.cancelled=0",task);
            if(!admin&&t.id("owner_id")!=user)throw new IllegalArgumentException("仅负责人或管理员可操作。");
            if(t.get("finished_at")!=null&&!t.is("status","REJECTED")&&!t.is("status","CANCELLED"))throw new IllegalArgumentException("任务已提交。");
            if(t.is("status","REJECTED"))update(c,"UPDATE dbo.stock_document SET status='CANCELLED',revision=revision+1 WHERE document_id=? AND status='REJECTED'",t.id("document_id"));
            if(action.equals("cancel")){update(c,"UPDATE dbo.count_task SET cancelled=1,finished_at=SYSDATETIME() WHERE task_id=?",task);return null;}
            if(!action.equals("finish")||note==null||note.isBlank()||note.length()>200)throw new IllegalArgumentException("请填写盘点说明或差异原因。");
            Long doc=null;
            for(Row line:list(c,"SELECT l.*,v.quantity FROM dbo.count_line l JOIN dbo.inventory v WITH(UPDLOCK,HOLDLOCK) ON v.inventory_id=l.inventory_id WHERE task_id=? ORDER BY l.inventory_id",task)){
                long inv=line.id("inventory_id");
                if(line.num("quantity").compareTo(line.num("book"))!=0)throw new IllegalArgumentException("账面数量已变化，请取消任务后重新生成清单。");
                String val=params.getOrDefault("q"+inv,new String[]{""})[0];
                if(!val.matches("[0-9]{1,9}(\\.[0-9]{1,3})?"))throw new IllegalArgumentException("请逐行填写非负实盘数量，最多三位小数。");
                BigDecimal actual=new BigDecimal(val),diff=actual.subtract(line.num("book"));
                update(c,"UPDATE dbo.count_line SET actual=? WHERE task_id=? AND inventory_id=?",actual,task,inv);
                if(diff.signum()==0)continue;
                if(doc==null)doc=insert(c,"INSERT dbo.stock_document(document_no,document_type,status,operator_id,remark,submitted_at) VALUES(?,'COUNT','PENDING',?,?,SYSDATETIME())","PD-"+UUID.randomUUID(),user,note);
                update(c,"INSERT dbo.stock_document_line(document_id,inventory_id,quantity,book_qty,actual_qty) VALUES(?,?,?,?,?)",doc,inv,diff.abs(),line.num("book"),actual);
            }
            update(c,"UPDATE dbo.count_task SET note=?,finished_at=SYSDATETIME(),document_id=? WHERE task_id=?",note,doc,task);
            return null;
        });
    }
}
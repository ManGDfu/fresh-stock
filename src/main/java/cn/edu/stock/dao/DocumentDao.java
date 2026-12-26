package cn.edu.stock.dao;
import cn.edu.stock.util.Database;
import java.sql.*;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import static cn.edu.stock.dao.Sql.*;

public class DocumentDao {
    public record Document(Row header,List<Row> lines){}
    public Document load(long id)throws SQLException{
        try(Connection c=Database.connect()){
            Row header=one(c,"""
                SELECT d.*,u.real_name maker,r.real_name reviewer,t.task_id,rev.document_id correction
                FROM dbo.stock_document d JOIN dbo.sys_user u ON d.operator_id=u.user_id
                LEFT JOIN dbo.sys_user r ON d.reviewer_id=r.user_id LEFT JOIN dbo.count_task t ON t.document_id=d.document_id
                LEFT JOIN dbo.stock_document rev ON rev.reversed_id=d.document_id WHERE d.document_id=?
                """,id);
            if(header.str("document_no").startsWith("FX90-"))
                header.put("remark",header.str("remark").replaceFirst("^[^·]{1,8} · ",""));
            var lines=list(c,"""
                SELECT l.*,v.batch_id,v.location_id,dest.location_id target,b.batch_no,b.expiry_date,i.item_name,i.unit,
                CONCAT(w.warehouse_name,' / ',z.zone_name,' / ',p.location_code) place,
                CASE WHEN dest.inventory_id IS NOT NULL THEN CONCAT(tw.warehouse_name,' / ',tz.zone_name,' / ',tp.location_code) END destination
                FROM dbo.stock_document_line l JOIN dbo.inventory v ON l.inventory_id=v.inventory_id
                JOIN dbo.item_batch b ON v.batch_id=b.batch_id JOIN dbo.item i ON b.item_id=i.item_id
                JOIN dbo.location p ON v.location_id=p.location_id JOIN dbo.warehouse_zone z ON p.zone_id=z.zone_id
                JOIN dbo.warehouse w ON z.warehouse_id=w.warehouse_id
                LEFT JOIN dbo.inventory dest ON l.target_id=dest.inventory_id LEFT JOIN dbo.location tp ON dest.location_id=tp.location_id
                LEFT JOIN dbo.warehouse_zone tz ON tp.zone_id=tz.zone_id LEFT JOIN dbo.warehouse tw ON tw.warehouse_id=tz.warehouse_id
                WHERE l.document_id=? ORDER BY l.line_id
                """,id);
            return new Document(header,lines);
        }
    }
    public static BigDecimal balance(Connection c,long id)throws SQLException{
        try(PreparedStatement s=c.prepareStatement("SELECT quantity FROM dbo.inventory WITH (UPDLOCK,HOLDLOCK) WHERE inventory_id=?")){
            s.setLong(1,id);try(ResultSet r=s.executeQuery()){if(!r.next())throw new IllegalArgumentException("库存不存在");return r.getBigDecimal(1);}
        }
    }
    public static void checkMaster(Connection c,long batch,long location,boolean receiving)throws SQLException{
        String sql="SELECT i.enabled,l.enabled,i.storage_type,z.temperature_type,b.expiry_date,b.production_date FROM dbo.item_batch b JOIN dbo.item i ON i.item_id=b.item_id "
            +"CROSS JOIN dbo.location l JOIN dbo.warehouse_zone z ON z.zone_id=l.zone_id WHERE b.batch_id=? AND l.location_id=?";
        try(PreparedStatement s=c.prepareStatement(sql)){
            s.setLong(1,batch);s.setLong(2,location);try(ResultSet r=s.executeQuery()){
                if(!r.next()||!r.getBoolean(1)||!r.getBoolean(2))throw new IllegalArgumentException("请选择启用的商品批次与库位。");
                if(receiving){
                    if(!r.getString(3).equals("ANY")&&!r.getString(3).equals(r.getString(4)))throw new IllegalArgumentException("库位温区与商品储存要求不符。");
                    if(r.getDate(5).toLocalDate().isBefore(LocalDate.now())||r.getDate(6).toLocalDate().isAfter(LocalDate.now()))throw new IllegalArgumentException("批次已过期或尚未生产，不能入库。");
                }
            }
        }
    }
    public static long inventoryId(Connection c,long batch,long location)throws SQLException{
        try(PreparedStatement s=c.prepareStatement("SELECT inventory_id FROM dbo.inventory WITH (UPDLOCK,HOLDLOCK) WHERE batch_id=? AND location_id=?")){
            s.setLong(1,batch);s.setLong(2,location);try(ResultSet r=s.executeQuery()){if(r.next())return r.getLong(1);}
        }
        try(PreparedStatement s=c.prepareStatement("INSERT INTO dbo.inventory(batch_id,location_id,quantity) VALUES(?,?,0)",Statement.RETURN_GENERATED_KEYS)){
            s.setLong(1,batch);s.setLong(2,location);s.executeUpdate();try(ResultSet r=s.getGeneratedKeys()){r.next();return r.getLong(1);}
        }
    }
}

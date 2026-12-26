package cn.edu.stock.dao;
import cn.edu.stock.util.Database;
import java.sql.*;

/** SQL Server 输出结构化数据，客户端仅接收当前用户可查的业务字段。 */
public class DashboardDao {
    private static final String DATA="""
        SELECT CONVERT(char(10),GETDATE(),23) today,
          JSON_QUERY(COALESCE((SELECT t.task_id id,t.scope_name name,CAST(IIF(t.owner_id=?,1,0) AS bit) mine FROM dbo.count_task t LEFT JOIN dbo.stock_document d ON t.document_id=d.document_id WHERE t.cancelled=0 AND (t.finished_at IS NULL OR d.status IN ('REJECTED','CANCELLED')) FOR JSON PATH),N'[]')) tasks,
          JSON_QUERY(COALESCE((SELECT item_id id,item_name name,item_type kind,unit,storage_type temp,specification spec,safety_stock safety,enabled FROM dbo.item FOR JSON PATH),N'[]')) items,
          JSON_QUERY(COALESCE((SELECT w.warehouse_id id,w.warehouse_name name FROM dbo.warehouse w FOR JSON PATH),N'[]')) stores,
          JSON_QUERY(COALESCE((SELECT l.location_id id,l.location_code code,l.enabled,z.zone_id zoneId,z.warehouse_id wh,z.zone_name zone,z.temperature_type temp
           FROM dbo.location l JOIN dbo.warehouse_zone z ON l.zone_id=z.zone_id ORDER BY z.zone_id,l.location_id FOR JSON PATH),N'[]')) places,
          JSON_QUERY(COALESCE((SELECT b.batch_id id,b.batch_no code,b.item_id sku,b.production_date made,b.expiry_date expiry,DATEDIFF(day,CAST(GETDATE() AS date),b.expiry_date) days
           FROM dbo.item_batch b ORDER BY b.expiry_date FOR JSON PATH),N'[]')) batches,
          JSON_QUERY(COALESCE((SELECT inventory_id id,batch_id batch,location_id loc,quantity qty FROM dbo.inventory WHERE quantity>0 FOR JSON PATH),N'[]')) stock,
          JSON_QUERY(COALESCE((SELECT d.document_id id,d.reversed_id reversed,d.document_no code,d.document_type kind,d.status state,CONVERT(char(10),d.occurred_at,23) day,
             CONVERT(char(5),d.occurred_at,108) clock,u.real_name operatorName,CAST(IIF(d.operator_id=?,1,0) AS bit) mine,
             CASE WHEN d.document_type='LOSS' THEN CASE WHEN d.document_no LIKE 'FX90-%' AND CHARINDEX(N' · ',d.remark)>0 THEN STUFF(d.remark,1,CHARINDEX(N' · ',d.remark)+2,'') ELSE d.remark END END reason
           FROM dbo.stock_document d JOIN dbo.sys_user u ON d.operator_id=u.user_id
           ORDER BY d.occurred_at DESC,d.document_id DESC FOR JSON PATH),N'[]')) docs,
          JSON_QUERY(COALESCE((SELECT DISTINCT f.document_id id,z.warehouse_id wh FROM dbo.stock_document_line f
           JOIN dbo.inventory i ON i.inventory_id=f.inventory_id OR i.inventory_id=f.target_id
           JOIN dbo.location l ON l.location_id=i.location_id JOIN dbo.warehouse_zone z ON z.zone_id=l.zone_id
           FOR JSON PATH),N'[]')) docScope,
          JSON_QUERY(COALESCE((SELECT f.document_id id,b.item_id sku,z.warehouse_id wh,v.location_id loc,v.batch_id batch,f.delta qty
           FROM dbo.stock_flow f JOIN dbo.inventory v ON f.inventory_id=v.inventory_id JOIN dbo.item_batch b ON b.batch_id=v.batch_id
           JOIN dbo.location l ON l.location_id=v.location_id JOIN dbo.warehouse_zone z ON z.zone_id=l.zone_id FOR JSON PATH),N'[]')) flow
        FOR JSON PATH,WITHOUT_ARRAY_WRAPPER
        """;
    public String snapshot(long user)throws SQLException{
        try(Connection c=Database.connect();PreparedStatement p=c.prepareStatement(DATA)){
            p.setLong(1,user);p.setLong(2,user);
            try(ResultSet r=p.executeQuery()){
                StringBuilder json=new StringBuilder();
                while(r.next())json.append(r.getString(1));
                return json.toString();
            }
        }
    }
}

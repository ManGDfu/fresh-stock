package cn.edu.stock.dao;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

public class CountDao{
 public List<Row> tasks(long id)throws SQLException{
    try(Connection c=Database.connect()){
        return list(c,"SELECT t.*,u.real_name,d.status,d.rejection FROM dbo.count_task t JOIN dbo.sys_user u ON t.owner_id=u.user_id LEFT JOIN dbo.stock_document d ON t.document_id=d.document_id WHERE ?=0 OR t.task_id=? ORDER BY task_id DESC",id,id);
    }
 }
 public List<Row> lines(long id)throws SQLException{
    try(Connection c=Database.connect()){
        return list(c,"""
          SELECT cl.*,i.item_name,i.unit,b.batch_no,w.warehouse_name,z.zone_name,l.location_code
          FROM dbo.count_line cl JOIN dbo.inventory v ON cl.inventory_id=v.inventory_id JOIN dbo.item_batch b ON v.batch_id=b.batch_id
          JOIN dbo.item i ON b.item_id=i.item_id JOIN dbo.location l ON v.location_id=l.location_id JOIN dbo.warehouse_zone z ON l.zone_id=z.zone_id JOIN dbo.warehouse w ON z.warehouse_id=w.warehouse_id
          WHERE task_id=? ORDER BY w.warehouse_name,z.zone_name,l.location_code
          """,id);
    }
 }
}
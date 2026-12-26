package cn.edu.stock.dao;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

public class AuditDao{
 public List<Row> search(String q,String from,String to)throws SQLException{
    try(Connection c=Database.connect()){
        var rows=list(c,"SELECT changed_at,actor,entity,record_id,before_data,after_data FROM dbo.operation_log WHERE CAST(changed_at AS date) BETWEEN ? AND ? AND CONCAT(actor,entity,before_data,after_data) LIKE ? ORDER BY log_id DESC",
            java.sql.Date.valueOf(from.isBlank()?"1900-01-01":from),java.sql.Date.valueOf(to.isBlank()?"9999-12-31":to),"%"+q+"%");
        for(Row row:rows)if(row.str("actor").endsWith("导入 FX90")||row.str("before_data").contains("FX90-")||row.str("after_data").contains("FX90-")){
            if(row.str("actor").endsWith("导入 FX90"))row.put("actor","批量导入 FX90");
            for(String key:List.of("before_data","after_data"))if(row.get(key)!=null)
                row.put(key,row.str(key).replaceAll("(\\\"remark\\\":\\\")[^\\\"]{1,8} · ","$1"));
        }
        return rows;
    }
 }
}
package cn.edu.stock.dao;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

public class AlertDao{
 public List<Row> history()throws SQLException{
    return transaction(c->{
        update(c,"EXEC dbo.sync_risks");
        return list(c,"SELECT a.*,u.real_name,d.document_no FROM dbo.alert_case a LEFT JOIN dbo.sys_user u ON a.handler=u.user_id LEFT JOIN dbo.stock_document d ON a.document_id=d.document_id ORDER BY a.closed_at,a.case_id DESC");
    });
 }
 public void handle(long id,long user,String note,String code)throws SQLException{
    if(note.isBlank()||note.length()>200)throw new IllegalArgumentException("请填写1至200字处理说明。");
    transaction(c->{
        Long doc=null;
        if(!code.isBlank()){
            Row row=one(c,"""
              SELECT TOP 1 d.document_id FROM dbo.stock_document d JOIN dbo.stock_flow f ON f.document_id=d.document_id
              JOIN dbo.inventory v ON f.inventory_id=v.inventory_id JOIN dbo.item_batch b ON b.batch_id=v.batch_id
              JOIN dbo.alert_case a ON (a.risk='LOW' AND a.ref_id=b.item_id OR a.risk<>'LOW' AND a.ref_id=v.inventory_id)
              WHERE a.case_id=? AND d.document_no=? AND d.status<>'CANCELLED'
              """,id,code);
            doc=row.id("document_id");
        }
        if(update(c,"UPDATE dbo.alert_case SET handler=?,note=?,document_id=?,started_at=COALESCE(started_at,SYSDATETIME()) WHERE case_id=?",user,note,doc,id)!=1)
            throw new IllegalArgumentException("预警不存在。");
        return null;
    });
 }
}
package cn.edu.stock.dao;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

public class UserDao {
 public long total(Connection c,boolean lock)throws SQLException{
    return one(c,"SELECT COUNT_BIG(*) total FROM dbo.sys_user"+(lock?" WITH(TABLOCKX,HOLDLOCK)":"")).id("total");
 }
 public List<Row> users()throws SQLException{
    try(Connection c=Database.connect()){return list(c,"SELECT user_id,username,real_name,role,enabled FROM dbo.sys_user ORDER BY user_id DESC");}
 }
 public long add(Connection c,String username,String hash,String name,String role)throws SQLException{
    if(!list(c,"SELECT user_id FROM dbo.sys_user WITH(UPDLOCK,HOLDLOCK) WHERE username=?",username).isEmpty())throw new IllegalArgumentException("用户名已存在。");
    return insert(c,"INSERT dbo.sys_user(username,password_hash,real_name,role) VALUES(?,?,?,?)",username,hash,name,role);
 }
 public List<Row> active(Connection c,String name)throws SQLException{return list(c,"SELECT * FROM dbo.sys_user WHERE username=? AND enabled=1",name);}
 public void toggle(Connection c,long id)throws SQLException{
    if(update(c,"UPDATE dbo.sys_user SET enabled=1-enabled WHERE user_id=?",id)!=1)throw new IllegalArgumentException("账号不存在。");
 }
 public Row lock(Connection c,long id)throws SQLException{return one(c,"SELECT password_hash FROM dbo.sys_user WITH(UPDLOCK) WHERE user_id=?",id);}
 public void password(Connection c,long id,String hash)throws SQLException{update(c,"UPDATE dbo.sys_user SET password_hash=? WHERE user_id=?",hash,id);}
}
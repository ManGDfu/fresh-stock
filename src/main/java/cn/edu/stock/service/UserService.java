package cn.edu.stock.service;
import cn.edu.stock.util.*;
import static cn.edu.stock.dao.Sql.*;
import java.sql.*;
import java.util.*;
import java.math.BigDecimal;

import cn.edu.stock.dao.UserDao;
public class UserService{
 private final UserDao dao=new UserDao();
 public record User(long id,String name,String role){}
 public boolean empty()throws SQLException{try(Connection c=Database.connect()){return dao.total(c,false)==0;}}
 public User login(String username,String secret)throws SQLException{
    try(Connection c=Database.connect()){
        for(Row r:dao.active(c,username))if(Password.verify(secret,r.str("password_hash")))return new User(r.id("user_id"),r.str("real_name"),r.str("role"));
        throw new IllegalArgumentException("用户名或密码错误。");
    }
 }
 public User create(boolean setup,boolean admin,String name,String username,String secret,String role)throws SQLException{
    if(!setup&&!admin||!List.of("KEEPER","ADMIN").contains(role)||setup&&!role.equals("ADMIN"))throw new IllegalArgumentException("角色无效。");
    if(name.isBlank()||name.length()>40||username.isBlank()||username.length()>40)throw new IllegalArgumentException("用户名和姓名应为1至40个字符。");
    String hash=Password.hash(secret);
    return transaction(c->{
        if(setup&&dao.total(c,true)!=0)throw new IllegalArgumentException("管理员已创建。");
        return new User(dao.add(c,username,hash,name,role),name,role);
    });
 }
 public void toggle(long current,long target,boolean admin)throws SQLException{
    if(!admin||current==target)throw new IllegalArgumentException("无法停用该账号。");
    transaction(c->{dao.toggle(c,target);return null;});
 }
 public void change(long id,String old,String next)throws SQLException{
    transaction(c->{if(!Password.verify(old,dao.lock(c,id).str("password_hash")))throw new IllegalArgumentException("当前密码错误。");
        dao.password(c,id,Password.hash(next));return null;});
 }
}
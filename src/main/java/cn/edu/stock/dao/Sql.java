package cn.edu.stock.dao;
import cn.edu.stock.util.Database;
import java.math.BigDecimal;
import java.sql.*;
import java.util.*;

/** 参数化 JDBC 查询。Row 在关闭 ResultSet 后仍可由 JSP 读取。 */
public final class Sql {
    private Sql(){}
    public static class Row extends LinkedHashMap<String,Object>{
        public String str(String k){return Objects.toString(get(k),"");}
        public long id(String k){return get(k)==null?0:((Number)get(k)).longValue();}
        public BigDecimal num(String k){return (BigDecimal)get(k);}
        public boolean is(String k,String value){return value.equals(str(k));}
        public String h(String k){return cn.edu.stock.util.Auth.h(str(k));}
    }
    public interface Work<T>{T run(Connection c)throws SQLException;}
    public static <T>T transaction(Work<T> work)throws SQLException{
        try(Connection c=Database.connect()){
            c.setAutoCommit(false);
            try{T result=work.run(c);c.commit();return result;}
            catch(SQLException|RuntimeException e){c.rollback();throw e;}
        }
    }
    private static void bind(PreparedStatement s,Object[] args)throws SQLException{
        for(int i=0;i<args.length;i++)s.setObject(i+1,args[i]);
    }
    public static int update(Connection c,String sql,Object... args)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql)){bind(s,args);return s.executeUpdate();}
    }
    public static long insert(Connection c,String sql,Object... args)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql,Statement.RETURN_GENERATED_KEYS)){
            bind(s,args);s.executeUpdate();
            try(ResultSet r=s.getGeneratedKeys()){if(!r.next())throw new SQLException("未返回记录编号");return r.getLong(1);}
        }
    }
    public static Row one(Connection c,String sql,Object... args)throws SQLException{
        var rows=list(c,sql,args);if(rows.isEmpty())throw new IllegalArgumentException("记录不存在或已变更。");return rows.get(0);
    }
    public static List<Row> list(Connection c,String sql,Object... args)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql)){
            bind(s,args);
            try(ResultSet r=s.executeQuery()){
                List<Row> rows=new ArrayList<>();var meta=r.getMetaData();
                while(r.next()){
                    Row row=new Row();
                    for(int i=1;i<=meta.getColumnCount();i++)row.put(meta.getColumnLabel(i),r.getObject(i));
                    rows.add(row);
                }
                return rows;
            }
        }
    }
}
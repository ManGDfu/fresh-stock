package cn.edu.stock.util;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

/** 从启动 Tomcat 的环境读取数据库凭据，避免将密码写进工程。 */
public final class Database {
    public static final ThreadLocal<String> actor=new ThreadLocal<>();
    private Database() { }

    public static Connection connect() throws SQLException {
        String user = System.getenv("STOCK_DB_USER");
        String password = System.getenv("STOCK_DB_PASSWORD");
        if (user == null || user.isBlank() || password == null || password.isEmpty()) {
            throw new SQLException("未配置 STOCK_DB_USER 或 STOCK_DB_PASSWORD，请使用start.ps1启动 Tomcat。");
        }
        try {
            Class.forName("com.microsoft.sqlserver.jdbc.SQLServerDriver");
        } catch (ClassNotFoundException exception) {
            throw new SQLException("未找到 SQL Server JDBC 驱动，请检查 WEB-INF/lib。", exception);
        }
        String url = "jdbc:sqlserver://127.0.0.1:1433;"
                + "databaseName=预制菜库存管理系统;"
                + "encrypt=true;trustServerCertificate=true;loginTimeout=5;";
        url=System.getenv().getOrDefault("STOCK_DB_URL",url);
        Connection c=DriverManager.getConnection(url,user,password);
        if(actor.get()!=null)try(var p=c.prepareStatement("EXEC sys.sp_set_session_context @key=N'actor',@value=?")){
            p.setString(1,actor.get());p.execute();
        }catch(SQLException e){c.close();throw e;}
        return c;
    }
}

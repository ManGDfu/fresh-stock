package cn.edu.stock.util;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;

/** 用项目专用数据库账号验证连接，只查询，不修改数据。 */
public class DatabaseConnectionTest {
    public static void main(String[] args) throws Exception {
        String url = "jdbc:sqlserver://127.0.0.1:1433;"
                + "databaseName=预制菜库存管理系统;"
                + "encrypt=true;trustServerCertificate=true;loginTimeout=5;";

        String user = System.getenv("STOCK_DB_USER");
        if (user == null || user.isEmpty()) {
            user = "stock_app";
        }
        String password = System.getenv("STOCK_DB_PASSWORD");
        if (password == null || password.isEmpty()) {
            throw new IllegalStateException("请通过项目根目录的check-db.ps1运行，并在终端输入数据库密码。");
        }

        Class.forName("com.microsoft.sqlserver.jdbc.SQLServerDriver");
        System.out.println("JDBC驱动加载成功");

        url=System.getenv().getOrDefault("STOCK_DB_URL",url);
        try (Connection connection = DriverManager.getConnection(url, user, password);
             Statement statement = connection.createStatement()) {
            statement.setQueryTimeout(5);
            if(args.length>0)statement.execute("SELECT TOP(0) t.task_id,a.case_id,d.reversed_id,d.submitted_at,i.storage_type,d.revision FROM dbo.count_task t CROSS JOIN dbo.alert_case a CROSS JOIN dbo.item i CROSS JOIN dbo.stock_document d CROSS JOIN dbo.stock_flow f CROSS JOIN dbo.sys_user u");
            String sql = "SELECT DB_NAME() AS database_name, SUSER_SNAME() AS login_name, "
                    + "(SELECT COUNT_BIG(*) FROM dbo.item) AS item_count";
            try (ResultSet result = statement.executeQuery(sql)) {
                if (result.next()) {
                    System.out.println("SQL Server数据库连接成功");
                    System.out.println("当前数据库：" + result.getString("database_name"));
                    System.out.println("登录账号：" + result.getString("login_name"));
                    System.out.println("商品表记录数：" + result.getLong("item_count"));
                }
            }
        }
    }
}

package cn.edu.stock.controller;
import cn.edu.stock.dao.DashboardDao;
import cn.edu.stock.util.Auth;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.http.*;
import javax.servlet.ServletException;

public class DashboardServlet extends HttpServlet {
    private final DashboardDao dao=new DashboardDao();
    protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException{
        if("/overview-data".equals(req.getServletPath())){
            res.setContentType("application/json;charset=UTF-8");
            try{res.getWriter().write(dao.snapshot(Auth.id(req)));}
            catch(SQLException e){getServletContext().log("工作台查询失败",e);res.setStatus(503);res.getWriter().write("{}");}
            return;
        }
        cn.edu.stock.util.View.page(req,res,"工作台","dashboard");
    }
}

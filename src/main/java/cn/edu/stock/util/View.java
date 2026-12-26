package cn.edu.stock.util;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.*;
import javax.servlet.http.*;

public final class View {
    private View(){}
    public static void page(HttpServletRequest request,HttpServletResponse response,String title,String page)throws IOException{
        response.setContentType("text/html;charset=UTF-8");
        request.setAttribute("title",title);
        request.setAttribute("screen",page);
        try{request.getRequestDispatcher("/WEB-INF/views/layout.jsp").forward(request,response);}
        catch(ServletException e){throw new IOException(e);}
    }
    public static void error(HttpServletRequest request,HttpServletResponse response,SQLException exception)throws IOException{
        request.getServletContext().log("数据库操作失败",exception);
        response.setStatus(500);
        request.setAttribute("error","数据库暂时不可用。如刚提交单据，请先核对单据状态再重试。");
        page(request,response,"服务暂时不可用","error");
    }
}
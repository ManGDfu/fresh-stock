package cn.edu.stock.controller;
import cn.edu.stock.util.*;
import javax.servlet.http.*;
import java.io.*;
import java.sql.SQLException;
import cn.edu.stock.dao.CountDao;
import cn.edu.stock.service.CountService;
public class CountServlet extends HttpServlet{
 private final CountService service=new CountService();
 private long number(HttpServletRequest r,String key){return Long.parseLong(java.util.Objects.toString(r.getParameter(key),"0"));}
 protected void doGet(HttpServletRequest r,HttpServletResponse s)throws IOException{
    try{
        long id=number(r,"id");CountDao dao=new CountDao();
        var rows=dao.tasks(id);
        if(id!=0&&rows.isEmpty()){s.sendError(404);return;}
        r.setAttribute("tasks",rows);
        if(id!=0)r.setAttribute("lines",dao.lines(id));
        View.page(r,s,"盘点任务","counts");
    }catch(SQLException e){View.error(r,s,e);}catch(IllegalArgumentException e){s.sendError(400);}
 }
 protected void doPost(HttpServletRequest r,HttpServletResponse s)throws IOException{
    try{
        long id=number(r,"id");
        if(id==0)id=service.create(Auth.id(r),number(r,"wh"),number(r,"zone"),number(r,"sku"));
        else service.finish(id,Auth.id(r),Auth.admin(r),r.getParameter("action"),r.getParameter("note"),r.getParameterMap());
        s.sendRedirect("counts?id="+id+"&result=done");
    }catch(SQLException e){View.error(r,s,e);}catch(IllegalArgumentException e){s.setStatus(400);r.setAttribute("error",e.getMessage());View.page(r,s,"盘点未提交","error");}
 }
}
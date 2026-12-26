package cn.edu.stock.controller;
import cn.edu.stock.util.*;
import javax.servlet.http.*;
import java.io.IOException;
public class AuditServlet extends HttpServlet{
 private String param(HttpServletRequest r,String key){return java.util.Objects.toString(r.getParameter(key),"");}
 protected void doGet(HttpServletRequest r,HttpServletResponse s)throws IOException{
    if(!Auth.admin(r)){s.sendError(403);return;}
    try{r.setAttribute("logs",new cn.edu.stock.dao.AuditDao().search(param(r,"q"),param(r,"from"),param(r,"to")));View.page(r,s,"操作记录","audit");}
    catch(IllegalArgumentException e){s.sendError(400);}catch(java.sql.SQLException e){View.error(r,s,e);}
 }
}
package cn.edu.stock.controller;
import cn.edu.stock.dao.AlertDao;
import cn.edu.stock.util.*;
import javax.servlet.http.*;
import java.io.*;
import java.sql.SQLException;
public class AlertsServlet extends HttpServlet{
 private final AlertDao dao=new AlertDao();
 protected void doGet(HttpServletRequest r,HttpServletResponse s)throws IOException{
    try{r.setAttribute("cases",dao.history());View.page(r,s,"预警统计","alerts");}catch(SQLException e){View.error(r,s,e);}
 }
 protected void doPost(HttpServletRequest r,HttpServletResponse s)throws IOException{
    try{dao.handle(Long.parseLong(r.getParameter("id")),Auth.id(r),java.util.Objects.toString(r.getParameter("note"),"").trim(),java.util.Objects.toString(r.getParameter("code"),"").trim());s.sendRedirect("alerts?tab=history&result=done");}
    catch(SQLException e){View.error(r,s,e);}catch(IllegalArgumentException e){s.setStatus(400);r.setAttribute("error","请核对说明与关联单号，单据须包含对应商品或库存记录。");View.page(r,s,"处理失败","error");}
 }
}
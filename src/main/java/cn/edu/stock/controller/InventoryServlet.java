package cn.edu.stock.controller;
import javax.servlet.http.*;
import java.io.IOException;
import cn.edu.stock.util.View;
public class InventoryServlet extends HttpServlet{
 protected void doGet(HttpServletRequest r,HttpServletResponse s)throws IOException{View.page(r,s,"库存查询","inventory");}
}
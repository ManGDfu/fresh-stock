package cn.edu.stock.controller;

import cn.edu.stock.service.StockService;
import cn.edu.stock.util.Auth;
import cn.edu.stock.util.Database;
import cn.edu.stock.util.View;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import javax.servlet.ServletException;
import javax.servlet.http.*;

public class DocumentsServlet extends HttpServlet {
    private final StockService stock=new StockService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws ServletException,IOException{
        try{
            boolean editing=req.getParameter("edit")!=null;
            if(editing||req.getParameter("id")!=null){
                long id=parseId(req.getParameter(editing?"edit":"id"));
                var model=new cn.edu.stock.dao.DocumentDao().load(id);
                var header=model.header();
                if(editing&&(header.id("task_id")>0||!List.of("DRAFT","REJECTED").contains(header.str("status"))||
                    (!Auth.admin(req)&&header.id("operator_id")!=Auth.id(req)))){res.sendError(403);return;}
                req.setAttribute("model",model);
            }
            View.page(req,res,"出入库管理",editing||req.getParameter("new")!=null?"form":req.getParameter("id")!=null?"detail":"documents");
        }catch(IllegalArgumentException ex){res.sendError(400);}
        catch(SQLException ex){View.error(req,res,ex);}
    }
    protected void doPost(HttpServletRequest req,HttpServletResponse res)throws ServletException,IOException{
        try{
            String action=req.getParameter("action");long id;int revision=Integer.parseInt(req.getParameter("revision"));
            if("create".equals(action)){
                String[] targets=req.getParameterValues("target");
                String[] batches=req.getParameterValues("batchId"),places=req.getParameterValues("locationId"),quantities=req.getParameterValues("quantity");
                if(batches==null||("MOVE".equals(req.getParameter("type"))&&(targets==null||targets.length!=batches.length))||places==null||quantities==null||batches.length!=places.length||batches.length!=quantities.length)
                    throw new IllegalArgumentException("明细行不完整。");
                List<StockService.Line> lines=new ArrayList<>();
                for(int i=0;i<batches.length;i++)lines.add(new StockService.Line(parseId(batches[i]),parseId(places[i]),new BigDecimal(quantities[i]),"MOVE".equals(req.getParameter("type"))?parseId(targets[i]):0));
                id=stock.create(req.getParameter("type"),req.getParameter("remark"),Auth.id(req),lines,Long.parseLong(req.getParameter("editId")),revision,Auth.admin(req));
            }else{
                id=parseId(req.getParameter("id"));
                if("submit".equals(action))stock.submit(id,Auth.id(req),revision,Auth.admin(req));
                else if("reject".equals(action))stock.reject(id,Auth.id(req),revision,Auth.admin(req),req.getParameter("reason"));
                else if("reverse".equals(action))id=stock.reverse(id,Auth.id(req),Auth.admin(req),req.getParameter("reason"));
                else if("post".equals(action))stock.post(id,Auth.id(req),revision,Auth.admin(req));else if("cancel".equals(action))stock.cancel(id,Auth.id(req),revision,Auth.admin(req));
                else throw new IllegalArgumentException("无效操作。");
            }
            res.sendRedirect(req.getContextPath()+"/documents?id="+id+"&result=done");
        }catch(IllegalArgumentException ex){res.setStatus(400);req.setAttribute("error",ex.getMessage());View.page(req,res,"单据操作失败","error");}
        catch(SQLException ex){getServletContext().log("单据操作失败",ex);View.error(req,res,ex);}
    }
    private static long parseId(String s){try{long id=Long.parseLong(s);if(id>0)return id;}catch(Exception ignored){}throw new IllegalArgumentException("编号无效。");}
    public static String label(String s){return switch(s){case "PENDING"->"待审核";case "REJECTED"->"已驳回";case "REVERSAL"->"红冲";case "MOVE"->"库位调拨";case "COUNT"->"盘点调整";case "RETURN"->"退货入库";case "IN"->"入库";case "OUT"->"普通出库";case "LOSS"->"损耗出库";case "DRAFT"->"草稿";case "POSTED"->"已过账";case "CANCELLED"->"已取消";default->s;};}
}

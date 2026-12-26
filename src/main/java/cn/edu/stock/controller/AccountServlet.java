package cn.edu.stock.controller;

import cn.edu.stock.util.Auth;
import cn.edu.stock.util.Database;
import cn.edu.stock.service.UserService;
import cn.edu.stock.dao.UserDao;
import cn.edu.stock.util.View;
import java.io.IOException;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import javax.servlet.ServletException;
import javax.servlet.http.*;

public class AccountServlet extends HttpServlet {
    private final UserService service=new UserService();
    protected void doGet(HttpServletRequest r,HttpServletResponse s)throws IOException{
        String path=r.getServletPath();
        try{
            switch(path){
                case "/login","/setup" -> {
                    if(Auth.id(r)>0){s.sendRedirect("dashboard");return;}
                    boolean setup=service.empty();
                    if(setup!=path.equals("/setup")){s.sendRedirect(setup?"setup":"login");return;}
                    if(r.getParameter("expired")!=null&&r.getAttribute("error")==null)r.setAttribute("error","会话已过期，请重新登录。");
                    View.page(r,s,setup?"创建首位管理员":"账号登录","login");
                }
                case "/password" -> View.page(r,s,"修改密码","password");
                case "/users" -> {
                    if(!Auth.admin(r)){s.sendError(403);return;}
                    r.setAttribute("users",new UserDao().users());View.page(r,s,"用户管理","users");
                }
                default -> s.sendError(405);
            }
        }catch(SQLException e){View.error(r,s,e);}
    }
    private String val(HttpServletRequest r,String key){return java.util.Objects.toString(r.getParameter(key),"");}
    protected void doPost(HttpServletRequest r,HttpServletResponse s)throws IOException{
        String path=r.getServletPath();
        try{
            boolean setup=path.equals("/setup");
            if(path.equals("/logout")){r.getSession().invalidate();s.sendRedirect("login");return;}
            if(path.equals("/password")){
                service.change(Auth.id(r),val(r,"oldPassword"),val(r,"newPassword"));
                r.getSession().invalidate();s.sendRedirect("login");return;
            }
            if(path.equals("/users")&&!Auth.admin(r)){s.sendError(403);return;}
            UserService.User u=null;
            if(path.equals("/login"))u=service.login(text(r,"username"),val(r,"password"));
            else if(setup||"create".equals(r.getParameter("action")))u=service.create(setup,Auth.admin(r),text(r,"realName"),text(r,"username"),val(r,"password"),setup?"ADMIN":text(r,"role"));
            else if("toggle".equals(r.getParameter("action")))service.toggle(Auth.id(r),Long.parseLong(text(r,"id")),Auth.admin(r));
            else throw new IllegalArgumentException("操作无效。");
            if(path.equals("/users")){s.sendRedirect("users?result=done");return;}
            login(r,u.id(),u.name(),u.role());s.sendRedirect("dashboard");
        }catch(IllegalArgumentException e){s.setStatus(400);r.setAttribute("error",e.getMessage());doGet(r,s);}
        catch(SQLException e){View.error(r,s,e);}
    }
    private static void login(HttpServletRequest r,long id,String name,String role){
        HttpSession old=r.getSession(false);if(old!=null)old.invalidate();HttpSession s=r.getSession(true);s.setAttribute("userId",id);
        s.setAttribute("realName",name);s.setAttribute("role",role);s.setMaxInactiveInterval(30*60);Auth.csrf(r);
    }
    private static String text(HttpServletRequest r,String key){String s=r.getParameter(key);return s==null?"":s.trim();}
}

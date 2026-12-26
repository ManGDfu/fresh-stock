package cn.edu.stock.filter;

import cn.edu.stock.util.Auth;
import cn.edu.stock.util.Database;
import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import javax.servlet.Filter;
import javax.servlet.FilterChain;
import javax.servlet.ServletException;
import javax.servlet.ServletRequest;
import javax.servlet.ServletResponse;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

public class AuthFilter implements Filter {
    @Override public void doFilter(ServletRequest req, ServletResponse res, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest request = (HttpServletRequest) req;
        HttpServletResponse response = (HttpServletResponse) res;
        String path = request.getServletPath();
        boolean publicPath = path.equals("/") || path.equals("/index.jsp") || path.equals("/login")
                || path.equals("/setup") || path.equals("/health") || path.startsWith("/assets/");
        if (!publicPath && Auth.id(request) == 0) {
            response.sendRedirect(request.getContextPath() + (request.getRequestedSessionId()!=null?"/login?expired=1":"/login")); return;
        }
        if (!publicPath) {
            try (Connection c=Database.connect(); PreparedStatement s=c.prepareStatement(
                    "SELECT real_name,role,enabled FROM dbo.sys_user WHERE user_id=?")) {
                s.setLong(1,Auth.id(request));
                try(ResultSet r=s.executeQuery()) {
                    if(!r.next() || !r.getBoolean(3)) {
                        request.getSession().invalidate();response.sendRedirect(request.getContextPath()+"/login");return;
                    }
                    request.getSession().setAttribute("realName",r.getString(1));
                    request.getSession().setAttribute("role",r.getString(2));
                }
            } catch (SQLException exception) {
                cn.edu.stock.util.View.error(request,response,exception);return;
            }
        }
        if ("POST".equalsIgnoreCase(request.getMethod()) && !Auth.validCsrf(request)) {
            if(path.equals("/login")||path.equals("/setup")){
                response.sendRedirect(request.getContextPath()+(Auth.id(request)>0?"/dashboard":"/login?expired=1"));return;
            }
            response.setStatus(403);
            request.setAttribute("error","表单已过期，请重新打开页面核对。");cn.edu.stock.util.View.page(request,response,"表单已过期","error");return;
        }
        if(!path.startsWith("/assets/"))response.setHeader("Cache-Control","no-store");
        if("POST".equalsIgnoreCase(request.getMethod())&&Auth.id(request)>0)Database.actor.set(Auth.name(request)+" #"+Auth.id(request));
        try{chain.doFilter(req,res);}finally{Database.actor.remove();}
    }
}

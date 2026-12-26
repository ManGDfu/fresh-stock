package cn.edu.stock.controller;

import static cn.edu.stock.service.MasterDataService.*;
import cn.edu.stock.dao.MasterDataDao;
import cn.edu.stock.dao.MasterDataDao.Field;
import cn.edu.stock.dao.MasterDataDao.Kind;
import cn.edu.stock.util.Auth;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** 商品、仓库、库区、库位与批次的基础资料页面。 */
public class MasterDataServlet extends HttpServlet {
    private final MasterDataDao dao = new MasterDataDao();

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        Kind kind = kind(request, response);
        if (kind == null) return;
        String result = request.getParameter("result");
        if ("saved".equals(result)) request.setAttribute("message", kind.title() + "已保存。");
        if ("deleted".equals(result)) request.setAttribute("message", kind.title() + "已删除。");
        if ("enabled".equals(result)) request.setAttribute("message", "状态已更新。");
        String edit = request.getParameter("edit");
        if (edit != null) {
            try {
                long id = positiveId(edit);
                Map<String, Object> row = dao.find(kind, id);
                if (row == null) throw new IllegalArgumentException("要编辑的记录不存在。");
                Map<String, String> form = new LinkedHashMap<>();
                form.put("id", edit);
                for (Field field : kind.fields()) {
                    Object value = row.get(field.column());
                    if ("boolean".equals(field.type())) form.put(field.key(), Boolean.TRUE.equals(value) ? "1" : "0");
                    else form.put(field.key(), value == null ? "" : value.toString());
                }
                request.setAttribute("form", form);
            } catch (IllegalArgumentException | SQLException exception) {
                request.setAttribute("error", exception.getMessage());
            }
        }
        showPage(kind, request, response);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        Kind kind = kind(request, response);
        if (kind == null) return;
        if (!Auth.admin(request) && kind != MasterDataDao.BATCHES) { response.sendError(403); return; }
        request.setCharacterEncoding("UTF-8");
        String action = trimmed(request, "action");
        Map<String, String> form = new LinkedHashMap<>();
        for (Field field : kind.fields()) form.put(field.key(), trimmed(request, field.key()));
        form.put("id", trimmed(request, "id"));
        try {
            Long id = form.get("id").isEmpty() ? null : positiveId(form.get("id"));
            if ("import".equals(action)){
                String raw=request.getParameter("rows");
                importRows(dao,kind,raw);
                redirect(request,response,kind,"saved");
            }else if ("save".equals(action)) {
                validate(kind, form);
                dao.save(kind, id, form);
                redirect(request, response, kind, "saved");
            } else if ("delete".equals(action) && id != null) {
                dao.delete(kind, id);
                redirect(request, response, kind, "deleted");
            } else if ("toggle".equals(action) && id != null) {
                dao.toggle(kind, id, "1".equals(trimmed(request, "enabled")));
                redirect(request, response, kind, "enabled");
            } else throw new IllegalArgumentException("操作无效。");
        } catch (IllegalArgumentException exception) {
            response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
            request.setAttribute("error", exception.getMessage());
            if ("save".equals(action)) request.setAttribute("form", form);
            showPage(kind, request, response);
        } catch (SQLException exception) {
            getServletContext().log("基础资料操作失败: " + kind.slug(), exception);
            response.setStatus(HttpServletResponse.SC_CONFLICT);
            String message = exception.getMessage();
            if (exception.getErrorCode() == 2627 || exception.getErrorCode() == 2601)
                message = "同一范围内已有相同名称或编码，请修改后重试。";
            else if (exception.getErrorCode() == 547)
                message = "该资料已被其他记录引用，不能删除或关联到无效记录。";
            else if (exception.getErrorCode() == 208)
                message = "缺少数据表，请先执行数据库升级.sql。";
            else if (exception.getSQLState() != null || message == null)
                message = "保存失败，请检查数据库和 Tomcat 日志。";
            request.setAttribute("error", message);
            if ("save".equals(action)) request.setAttribute("form", form);
            showPage(kind, request, response);
        }
    }

    private void showPage(Kind kind, HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        request.setAttribute("kind", kind);
        request.setAttribute("kinds", MasterDataDao.KINDS);
        request.setAttribute("query", trimmed(request, "q"));
        request.setAttribute("filterType", trimmed(request, "type"));
        request.setAttribute("filterParent", trimmed(request, "parent"));
        request.setAttribute("filterExpiry", trimmed(request, "expiry"));
        try {
            Long parent = trimmed(request, "parent").isEmpty() ? null : positiveId(trimmed(request, "parent"));
            request.setAttribute("rows", dao.findAll(kind, trimmed(request, "q"), trimmed(request, "type"),
                    parent, trimmed(request, "expiry"),trimmed(request,"enabled")));
            request.setAttribute("warehouses", dao.options(MasterDataDao.WAREHOUSES));
            request.setAttribute("zones", dao.options(MasterDataDao.ZONES));
            request.setAttribute("items", dao.options(MasterDataDao.ITEMS));
        } catch (SQLException | IllegalArgumentException exception) {
            getServletContext().log("基础资料查询失败: " + kind.slug(), exception);
            response.setStatus(HttpServletResponse.SC_INTERNAL_SERVER_ERROR);
            if (request.getAttribute("error") == null)
                request.setAttribute("error", "资料暂时无法加载，请稍后重试。");
        }
        request.getRequestDispatcher("/WEB-INF/views/master.jsp").forward(request, response);
    }

    private static Kind kind(HttpServletRequest request, HttpServletResponse response) throws IOException {
        Kind kind = MasterDataDao.kind(request.getServletPath().substring(1));
        if (kind == null) response.sendError(HttpServletResponse.SC_NOT_FOUND);
        return kind;
    }

    private static String trimmed(HttpServletRequest request, String key) {
        String value = request.getParameter(key);
        return value == null ? "" : value.trim();
    }

    private static void redirect(HttpServletRequest request, HttpServletResponse response, Kind kind, String result)
            throws IOException {
        response.sendRedirect(request.getContextPath() + "/" + kind.slug() + "?result=" + result);
    }
}

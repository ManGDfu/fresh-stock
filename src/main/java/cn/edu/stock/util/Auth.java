package cn.edu.stock.util;

import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpSession;

public final class Auth {
    private static final SecureRandom RANDOM = new SecureRandom();
    private Auth() { }
    public static long id(HttpServletRequest request) {
        Object value = request.getSession(false) == null ? null : request.getSession(false).getAttribute("userId");
        return value instanceof Long id ? id : 0;
    }
    public static String name(HttpServletRequest request) {
        Object value = request.getSession(false) == null ? null : request.getSession(false).getAttribute("realName");
        return value == null ? "" : value.toString();
    }
    public static boolean admin(HttpServletRequest request) {
        return request.getSession(false) != null && "ADMIN".equals(request.getSession(false).getAttribute("role"));
    }
    public static String csrf(HttpServletRequest request) {
        HttpSession session = request.getSession();
        Object existing = session.getAttribute("csrf");
        if (existing != null) return existing.toString();
        byte[] bytes = new byte[32]; RANDOM.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        session.setAttribute("csrf", token);
        return token;
    }
    public static boolean validCsrf(HttpServletRequest request) {
        HttpSession session = request.getSession(false);
        String token = request.getParameter("csrf");
        Object expected = session == null ? null : session.getAttribute("csrf");
        return token != null && expected != null && MessageDigest.isEqual(
                token.getBytes(java.nio.charset.StandardCharsets.UTF_8),
                expected.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }
    public static String h(Object value) {
        if (value == null) return "";
        return String.valueOf(value).replace("&", "&amp;").replace("<", "&lt;")
                .replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;");
    }
}

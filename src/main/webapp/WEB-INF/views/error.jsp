<%@ page contentType="text/html;charset=UTF-8" import="cn.edu.stock.util.Auth" %>
<%int code=response.getStatus();String msg=(String)request.getAttribute("error");%>
<section class="panel problem"><b>鲜序 · <%=code%></b><h1><%=code==403?"暂无操作权限":code==404?"页面不存在":code>=500?"服务暂时不可用":"操作未完成"%></h1>
<p><%=msg!=null?Auth.h(msg):code==403?"请核对当前登录角色或刷新表单。":code==404?"请检查访问地址。":"请核对提交内容，稍后重试。"%></p>
<button onclick="history.back()">返回上一页</button>　<a href="<%=request.getContextPath()%>/dashboard">返回工作台</a></section>
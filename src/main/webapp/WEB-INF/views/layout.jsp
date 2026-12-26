<%@ page contentType="text/html;charset=UTF-8" import="cn.edu.stock.util.Auth" %>
<%String base=request.getContextPath(),screen=(String)request.getAttribute("screen"),title=Auth.h((String)request.getAttribute("title"));boolean guest=Auth.id(request)==0||screen.equals("login");%>
<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title><%=title%> | 鲜序</title>
<%for(String css:new String[]{"style","functional","ops","suite"}){%><link rel="stylesheet" href="<%=base%>/assets/<%=css%>.css?v=41"><%}%>
</head><body class="dashboard-page" data-page="<%=screen%>">
<%if(!guest){%>
<aside class="sidebar" data-admin="<%=Auth.admin(request)%>"><a class="brand" href="<%=base%>/dashboard"><span class="brand-mark"><i></i><i></i><i></i></span><span class="brand-name">鲜序<small>预制菜库存管理系统</small></span></a><nav aria-label="主导航"></nav></aside>
<div class="workspace"><header class="workspace-header"><div class="breadcrumb"><%=title%></div><div class="account"><span><%=Auth.h(Auth.name(request))%></span><a href="<%=base%>/password">修改密码</a><form method="post" action="<%=base%>/logout"><input type="hidden" name="csrf" value="<%=Auth.csrf(request)%>"><button class="text-button">退出</button></form></div></header>
<main class="dashboard-main functional-main">
<%}else{%><main class="welcome"><%}%>
<%if("done".equals(request.getParameter("result"))){%><div class="flash" role="status">操作已完成</div><%}%>
<jsp:include page='<%=screen+".jsp"%>'/>
</main><%if(!guest){%></div><%}%>
<script src="<%=base%>/assets/app.js?v=41"></script><script src="<%=base%>/assets/suite.js?v=41"></script></body></html>
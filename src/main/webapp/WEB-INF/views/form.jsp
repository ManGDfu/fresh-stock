<%@ page contentType="text/html;charset=UTF-8" import="cn.edu.stock.util.Auth,cn.edu.stock.dao.DocumentDao.Document,cn.edu.stock.service.StockService,static cn.edu.stock.controller.DocumentsServlet.label" %>
<%Document model=(Document)request.getAttribute("model");cn.edu.stock.dao.Sql.Row doc=model==null?new cn.edu.stock.dao.Sql.Row():model.header();long id=doc.id("document_id");String type=doc.str("document_type"),state=doc.str("status");boolean admin=Auth.admin(request),own=admin||Auth.id(request)==doc.id("operator_id");String token=Auth.csrf(request);%>
<section class="panel"><div class="linebar"><h1><%=id==0?"新建":"修改"%>单据</h1><a href="documents">返回列表</a></div>
<form method="post" action="documents" id="document-form" data-confirm="确认保存这些批次和数量？保存草稿不会变动库存。">
<input type="hidden" name="action" value="create"><input type="hidden" name="editId" value="<%=id%>"><input type="hidden" name="revision" value="<%=doc.id("revision")%>"><input type="hidden" name="csrf" value="<%=token%>">
<div class="linebar"><label>业务类型 <select name="type" data-value="<%=id>0?type:Auth.h(request.getParameter("type"))%>">
<%for(String t:new String[]{"IN","OUT","MOVE","RETURN","LOSS","COUNT"}){%><option value="<%=t%>"><%=label(t)%></option><%}%></select></label>
<label>备注 / 原因 <input name="remark" maxlength="200" value="<%=doc.h("remark")%>"></label></div>
<div id="fefo" class="linebar" hidden><b>近效期优先</b><select id="product"></select><select id="store"></select><input type="number" id="need" placeholder="所需总量" step=".001"><button type="button" id="allocate">推荐批次</button><span role="status"></span></div>
<p id="guide">正在加载批次…</p><div id="doc-lines">
<%if(model!=null)for(cn.edu.stock.dao.Sql.Row r:model.lines()){%><i hidden data-line="<%=r.id("batch_id")%>,<%=r.id("location_id")%>,<%=r.get("actual_qty")==null?r.num("quantity"):r.num("actual_qty")%>,<%=r.id("target")%>"></i><%}%></div>
<template id="line-template"><div class="doc-line"><label>查找商品<input type="search" placeholder="名称或批次"></label><label>商品 / 批次 / 到期日<select name="batchId" required></select></label><label>筛选仓库<select><option value="">全部仓库</option></select></label><label>库位<select name="locationId" required></select></label><label>调入库位<select name="target"></select></label><label><span>数量</span><input name="quantity" type="number" step=".001" required></label><small></small><button type="button">移除</button></div></template>
<div class="linebar"><button type="button" id="add-line">增加明细行</button><button class="solid" disabled>保存草稿</button></div></form></section>
<script defer src="assets/document.js?v=41"></script>
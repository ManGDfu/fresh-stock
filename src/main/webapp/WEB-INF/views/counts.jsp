<%@ page contentType="text/html;charset=UTF-8" import="java.util.List,cn.edu.stock.dao.Sql.Row,cn.edu.stock.util.Auth,static cn.edu.stock.controller.DocumentsServlet.label" %>
<%List<Row> tasks=(List<Row>)request.getAttribute("tasks");List<Row> lines=(List<Row>)request.getAttribute("lines");%>
<section class="panel"><div class="linebar"><h1>盘点任务</h1><a href="counts">任务列表</a><button onclick="print()">打印清单</button></div>
<form method="post" action="counts" data-confirm="确认执行盘点操作？有差异的清单将提交管理员审核。">
<input type="hidden" name="csrf" value="<%=Auth.csrf(request)%>">
<%if(lines==null){%>
<div class="linebar" id="scope"><select name="wh"></select><select name="zone"></select><select name="sku"></select><button disabled class="solid">生成在库盘点清单</button></div>
<%for(Row t:tasks){%><a class="detail" href="?id=<%=t.id("task_id")%>">#<%=t.id("task_id")%>　<%=t.h("scope_name")%> · <%=t.h("real_name")%>　<%=t.h("created_at")%>　<b><%=t.is("cancelled","true")?"任务已取消":t.get("document_id")!=null?label(t.str("status")):t.get("finished_at")!=null?"账实相符":"待盘点"%></b></a><%}if(tasks.isEmpty()){%>暂无任务，选择范围后生成清单。<%}%>
<%}else{Row t=tasks.get(0);boolean edit=!t.is("cancelled","true")&&(t.get("finished_at")==null||t.is("status","REJECTED")||t.is("status","CANCELLED"))&&(Auth.admin(request)||Auth.id(request)==t.id("owner_id"));%>
<h2>#<%=t.id("task_id")%>　<%=t.h("scope_name")%> · <%=t.h("real_name")%></h2>
<p><%=t.h("note")%>　<%=t.h("rejection")%></p>
<%if(t.id("document_id")!=0){%><a href="documents?id=<%=t.id("document_id")%>">查看调整单 · <%=label(t.str("status"))%></a><%}%>
<input type="hidden" name="id" value="<%=t.id("task_id")%>">
<div class="scroll"><table id="count-grid"><thead><tr><th>商品</th><th>批次</th><th>位置</th><th>账面</th><th>实盘</th><th>差异</th></tr></thead><tbody>
<%for(Row l:lines){%><tr><td><%=l.h("item_name")%> · <%=l.h("unit")%></td><td><%=l.h("batch_no")%></td><td><%=l.h("warehouse_name")%> / <%=l.h("zone_name")%> / <%=l.h("location_code")%></td><td><%=l.num("book")%></td>
<td><%if(edit){%><input type="number" min="0" step=".001" name="q<%=l.id("inventory_id")%>" value="<%=l.h("actual")%>" required><%}else{%><%=l.h("actual")%><%}%></td><td><%=l.num("actual")==null?"—":l.num("actual").subtract(l.num("book"))%></td></tr><%}%>
</tbody></table></div>
<%if(edit){%><div class="linebar"><input name="note" required placeholder="盘点说明 / 差异原因" maxlength="200"><button class="solid" name="action" value="finish">提交盘点</button><button name="action" value="cancel" formnovalidate>取消任务</button></div><%}%>
<%}%></form></section>
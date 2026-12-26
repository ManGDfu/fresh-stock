<%@ page contentType="text/html;charset=UTF-8" import="cn.edu.stock.util.Auth,cn.edu.stock.dao.DocumentDao.Document,cn.edu.stock.service.StockService,static cn.edu.stock.controller.DocumentsServlet.label" %>
<%Document model=(Document)request.getAttribute("model");cn.edu.stock.dao.Sql.Row doc=model==null?new cn.edu.stock.dao.Sql.Row():model.header();long id=doc.id("document_id");String type=doc.str("document_type"),state=doc.str("status");boolean admin=Auth.admin(request),own=admin||Auth.id(request)==doc.id("operator_id");String token=Auth.csrf(request);%>
<section class="panel printable"><div class="linebar"><h1><%=label(type)%> · <%=doc.h("document_no")%></h1><strong class="tag <%=state%>"><%=label(state)%></strong>
<button onclick="print()">打印单据</button><a href="documents">全部单据</a></div>
<p>经办人　<%=doc.h("maker")%>　　业务时间　<%=doc.h("occurred_at")%>　　备注　<%=doc.h("remark")%></p>
<%if(doc.get("submitted_at")!=null||doc.get("reviewer_id")!=null){%>
<p>提交时间　<%=doc.h("submitted_at")%>　　审核 / 过账人　<%=doc.h("reviewer")%>　　处理时间　<%=doc.h("reviewed_at")%></p><%}%>
<%if(state.equals("REJECTED")){%><p class="warn">驳回原因　<%=doc.h("rejection")%></p><%}%>
<%if(doc.id("reversed_id")>0){%><a href="?id=<%=doc.id("reversed_id")%>">查看被冲销原单</a><%}%>
<%if(doc.id("correction")>0){%><a href="?id=<%=doc.id("correction")%>">已红冲 · 查看反向单据</a><%}%>
<div class="scroll"><table><thead><tr><th>商品 / 批次</th><th>到期日</th><th>仓库 / 库区 / 库位</th><th>调入位置</th><th>变动数量</th><th>调整前 → 后</th></tr></thead><tbody>
<%for(cn.edu.stock.dao.Sql.Row r:model.lines()){%><tr><td><a href="inventory?tab=trace&batch=<%=r.id("batch_id")%>"><%=r.h("item_name")%> · <%=r.h("batch_no")%></a></td>
<td><%=r.h("expiry_date")%></td><td><%=r.h("place")%></td><td><%=r.h("destination")%></td>
<td><%=r.get("actual_qty")==null?r.h("quantity"):r.num("actual_qty").subtract(r.num("book_qty"))%> <%=r.h("unit")%></td><td><%=r.get("actual_qty")==null?"—":r.h("book_qty")+" → "+r.h("actual_qty")%></td></tr><%}%>
</tbody></table></div>
<%if(doc.id("task_id")>0){%><a href="counts?id=<%=doc.id("task_id")%>">盘点任务详情</a><%}%>
<form method="post" class="linebar actions" data-confirm="确认执行该单据操作？过账和红冲将改变库存。">
<input type="hidden" name="csrf" value="<%=token%>"><input type="hidden" name="id" value="<%=id%>"><input type="hidden" name="revision" value="<%=doc.id("revision")%>">
<%if(own&&(state.equals("DRAFT")||state.equals("REJECTED"))){%>
<%if(doc.id("task_id")==0){%><a href="?edit=<%=id%>">修改单据</a><%}%>
<%if(state.equals("DRAFT")){%><button class="solid" name="action" value="<%=StockService.restricted(type)?"submit":"post"%>"><%=StockService.restricted(type)?"提交审核":"确认过账"%></button><%}%>
<button name="action" value="cancel">取消单据</button><%}%>
<%if(admin&&state.equals("PENDING")){%><button class="solid" name="action" value="post" formnovalidate>审核通过并过账</button>
<input name="reason" placeholder="驳回原因" maxlength="200" required><button name="action" value="reject">驳回</button><%}%>
<%if(admin&&state.equals("POSTED")&&!type.equals("REVERSAL")&&doc.id("correction")==0){%>
<input name="reason" placeholder="红冲原因" maxlength="200" required><button name="action" value="reverse">红冲原单</button><%}%>
</form></section>
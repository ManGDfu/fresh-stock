<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.List,java.util.Map,cn.edu.stock.dao.MasterDataDao,cn.edu.stock.dao.MasterDataDao.Kind,cn.edu.stock.dao.MasterDataDao.Field,cn.edu.stock.util.Auth" %>
<%!
private String h(Object value) {
    if (value == null) return "";
    return String.valueOf(value).replace("&", "&amp;").replace("<", "&lt;")
            .replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;");
}
private String label(String type, Object value, List<Map<String,Object>> warehouses,
                     List<Map<String,Object>> zones, List<Map<String,Object>> items) {
    if (value == null) return "";
    if ("itemType".equals(type)) {
        if ("RAW".equals(value)) return "原料";
        if ("SEMI".equals(value)) return "半成品";
        if ("FINISHED".equals(value)) return "成品";
    }
    if ("temperature".equals(type)) {
        if ("ANY".equals(value)) return "未指定";
        if ("AMBIENT".equals(value)) return "常温";
        if ("CHILLED".equals(value)) return "冷藏";
        if ("FROZEN".equals(value)) return "冷冻";
    }
    if ("boolean".equals(type)) return Boolean.TRUE.equals(value) ? "启用" : "停用";
    List<Map<String,Object>> options = "warehouse".equals(type) ? warehouses
            : "zone".equals(type) ? zones : "item".equals(type) ? items : null;
    if (options != null) for (Map<String,Object> option : options)
        if (String.valueOf(option.get("option_id")).equals(String.valueOf(value)))
            return String.valueOf(option.get("option_label"));
    return String.valueOf(value);
}
%>
<%
Kind kind = (Kind) request.getAttribute("kind");
List<Kind> kinds = (List<Kind>) request.getAttribute("kinds");
List<Map<String,Object>> rows = (List<Map<String,Object>>) request.getAttribute("rows");
List<Map<String,Object>> warehouses = (List<Map<String,Object>>) request.getAttribute("warehouses");
List<Map<String,Object>> zones = (List<Map<String,Object>>) request.getAttribute("zones");
List<Map<String,Object>> items = (List<Map<String,Object>>) request.getAttribute("items");
Map<String,String> form = (Map<String,String>) request.getAttribute("form");
if (form == null) form = java.util.Collections.emptyMap();
String path = request.getContextPath() + "/" + kind.slug();
%>
<!DOCTYPE html>
<html lang="zh-CN">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title><%= h(kind.title()) %> | 鲜序</title>
  <link rel="stylesheet" href="<%= request.getContextPath() %>/assets/style.css?v=4">
  <link rel="stylesheet" href="<%= request.getContextPath() %>/assets/items.css?v=4">
<link rel="stylesheet" href="<%= request.getContextPath() %>/assets/ops.css?v=41"><link rel="stylesheet" href="assets/suite.css?v=41"></head>
<body class="dashboard-page">
<aside data-admin="<%= Auth.admin(request) %>" class="sidebar">
  <a class="brand" href="<%= request.getContextPath() %>/dashboard">
    <span class="brand-mark" aria-hidden="true"><i></i><i></i><i></i></span>
    <span class="brand-name">鲜序<small>预制菜库存管理系统</small></span>
  </a>
  <nav aria-label="主导航">
    <a class="nav-item" href="<%= request.getContextPath() %>/dashboard">工作台</a>
    <a class="nav-item active" href="<%= request.getContextPath() %>/items" aria-current="page">基础资料管理</a>
    <a class="nav-item" href="<%= request.getContextPath() %>/documents">出入库管理</a>
    <a class="nav-item" href="<%= request.getContextPath() %>/inventory">库存查询</a>
    <a class="nav-item" href="<%= request.getContextPath() %>/alerts">预警统计</a>
    <% if (Auth.admin(request)) { %><a class="nav-item" href="<%= request.getContextPath() %>/users">用户管理</a><% } %>
  <% if(Auth.admin(request)){ %><a class="nav-item" href="<%= request.getContextPath() %>/audit">操作记录</a><% } %></nav>
</aside>
<div class="workspace">
  <header class="workspace-header">
    <div class="breadcrumb">基础资料管理 / <%= h(kind.title()) %></div>
    <div class="account"><span><%= h(Auth.name(request)) %></span><a href="<%= request.getContextPath() %>/password">修改密码</a><form method="post" action="<%= request.getContextPath() %>/logout"><input type="hidden" name="csrf" value="<%= Auth.csrf(request) %>"><button class="text-button">退出</button></form></div>
  </header>
  <main class="dashboard-main items-main">
    <div class="items-heading"><h1>基础资料管理</h1></div>
    <nav class="master-tabs" aria-label="基础资料分类">
      <% for (Kind tab : kinds) { %>
        <a href="<%= request.getContextPath() %>/<%= tab.slug() %>" class="<%= tab == kind ? "selected" : "" %>"><%= h(tab.title()) %></a>
      <% } %>
    </nav>
    <% if (request.getAttribute("message") != null) { %>
      <div class="items-notice success" role="status"><%= h(request.getAttribute("message")) %></div>
    <% } %>
    <% if (request.getAttribute("error") != null) { %>
      <div class="items-notice error" role="alert"><%= h(request.getAttribute("error")) %></div>
    <% } %>
    <% if (Auth.admin(request) || kind == MasterDataDao.BATCHES) { %><section class="panel items-form-panel">
      <div class="items-list-heading">
        <h2><%= form.containsKey("id") && !form.get("id").isEmpty() ? "编辑" : "新增" %><%= h(kind.title()) %></h2>
        <% if (form.containsKey("id") && !form.get("id").isEmpty()) { %><a href="<%= path %>">取消编辑</a><% } %>
      </div>
      <form action="<%= path %>" method="post" class="item-form">
        <input type="hidden" name="csrf" value="<%= Auth.csrf(request) %>">
        <input type="hidden" name="action" value="save">
        <% if (form.containsKey("id")) { %><input type="hidden" name="id" value="<%= h(form.get("id")) %>"><% } %>
        <% if (kind == MasterDataDao.LOCATIONS) { %>
          <label><span class="field-label">按仓库筛选库区</span>
            <select id="warehouse-filter"><option value="">全部仓库</option>
              <% if (warehouses != null) for (Map<String,Object> option : warehouses) { %>
                <option value="<%= h(option.get("option_id")) %>"><%= h(option.get("option_label")) %></option>
              <% } %>
            </select>
          </label>
        <% } %>
        <% for (Field field : kind.fields()) { String value = form.getOrDefault(field.key(), ""); %>
          <label><span class="field-label"><%= h(field.label()) %><%= field.required() ? "<span class=\"required\">*</span>" : "" %></span>
          <% if ("itemType".equals(field.type())) { %>
            <select name="<%= field.key() %>" required>
              <option value="">请选择</option>
              <option value="RAW" <%= "RAW".equals(value) ? "selected" : "" %>>原料</option>
              <option value="SEMI" <%= "SEMI".equals(value) ? "selected" : "" %>>半成品</option>
              <option value="FINISHED" <%= "FINISHED".equals(value) ? "selected" : "" %>>成品</option>
            </select>
          <% } else if ("temperature".equals(field.type())) { %>
            <select name="<%= field.key() %>" required>
              <option value="">请选择</option>
              <% if(kind==MasterDataDao.ITEMS){ %><option value="ANY" <%= "ANY".equals(value)?"selected":"" %>>未指定</option><% } %><option value="AMBIENT" <%= "AMBIENT".equals(value) ? "selected" : "" %>>常温</option>
              <option value="CHILLED" <%= "CHILLED".equals(value) ? "selected" : "" %>>冷藏</option>
              <option value="FROZEN" <%= "FROZEN".equals(value) ? "selected" : "" %>>冷冻</option>
            </select>
          <% } else if ("warehouse".equals(field.type()) || "zone".equals(field.type()) || "item".equals(field.type())) {
              List<Map<String,Object>> options = "warehouse".equals(field.type()) ? warehouses : "zone".equals(field.type()) ? zones : items; %>
            <select name="<%= field.key() %>" required>
              <option value="">请选择</option>
              <% if (options != null) for (Map<String,Object> option : options) { String oid = String.valueOf(option.get("option_id")); %>
                <option value="<%= h(oid) %>" <%= oid.equals(value) ? "selected" : "" %>
                  <%= "zone".equals(field.type()) ? "data-parent=\"" + h(option.get("option_parent")) + "\"" : "" %>
                  <%= "item".equals(field.type()) && Boolean.FALSE.equals(option.get("option_enabled")) && !oid.equals(value) ? "disabled" : "" %>>
                  <%= h(option.get("option_label")) %><%= "item".equals(field.type()) && Boolean.FALSE.equals(option.get("option_enabled")) ? "（已停用）" : "" %>
                </option>
              <% } %>
            </select>
          <% } else if ("boolean".equals(field.type())) { %>
            <select name="<%= field.key() %>" required>
              <option value="1" <%= !"0".equals(value) ? "selected" : "" %>>启用</option>
              <option value="0" <%= "0".equals(value) ? "selected" : "" %>>停用</option>
            </select>
          <% } else { %>
            <input name="<%= field.key() %>" type="<%= "decimal".equals(field.type()) ? "number" : "date".equals(field.type()) ? "date" : "text" %>"
              <%= field.max() > 0 ? "maxlength=\"" + field.max() + "\"" : "" %>
              <%= "decimal".equals(field.type()) ? "min=\"0\" max=\"999999999.999\" step=\"0.001\"" : "" %>
              <%= field.required() ? "required" : "" %> value="<%= h(value) %>">
          <% } %>
          </label>
        <% } %>
        <div class="item-form-action"><button type="submit">保存<%= h(kind.title()) %></button></div>
      </form>
    <details class="bulk" <%= "import".equals(request.getParameter("action"))?"open":"" %>><summary>从表格批量新增</summary>
      <form method="post" action="<%= path %>"><input type="hidden" name="csrf" value="<%= Auth.csrf(request) %>"><input type="hidden" name="action" value="import">
      <p>从 Excel 复制数据行，不含表头。按顺序填写以下各列，每批最多 500 行。</p>
      <strong><% for(Field f:kind.fields()){ %><%= h(f.label()) %>　<% } %></strong>
      <p>关联项填编号，日期用 yyyy-MM-dd。商品类型用 RAW、SEMI、FINISHED，温区用 AMBIENT、CHILLED、FROZEN，商品未指定温区填 ANY。启用填 1，停用填 0。</p>
      <textarea name="rows" rows="5" required aria-label="批量新增数据"><%=h(request.getParameter("rows"))%></textarea><button class="primary action">整批保存</button></form></details>
    </section><% } %>
    <%if(kind==MasterDataDao.ITEMS&&rows!=null){%><div class="numbers"><%String[] codes={"","RAW","SEMI","FINISHED"},names={"筛选结果","原料","半成品","成品"};for(int n=0;n<4;n++){int count=0;for(Map<String,Object> row:rows)if(n==0||codes[n].equals(row.get("item_type")))count++;%><div><%=names[n]%><b><%=count%></b></div><%}%></div><%}%>
    <section class="panel items-list-panel">
      <div class="items-list-heading"><h2><%= h(kind.title()) %>列表</h2><span>共 <%= rows == null ? "—" : rows.size() %> 条</span></div>
      <form class="master-search" action="<%= path %>" method="get"><%if(kind==MasterDataDao.ITEMS||kind==MasterDataDao.LOCATIONS){%><select name="enabled"><option value="">全部状态</option><option value="1" <%="1".equals(request.getParameter("enabled"))?"selected":""%>>启用</option><option value="0" <%="0".equals(request.getParameter("enabled"))?"selected":""%>>停用</option></select><%}%>
        <input name="q" value="<%= h(request.getAttribute("query")) %>" placeholder="按<%= h(kind.fields().get(kind == MasterDataDao.ZONES || kind == MasterDataDao.BATCHES || kind == MasterDataDao.LOCATIONS ? 1 : 0).label()) %>搜索">
        <% if (kind == MasterDataDao.ITEMS) { String selected = String.valueOf(request.getAttribute("filterType")); %>
          <select name="type"><option value="">全部类型</option>
            <option value="RAW" <%= "RAW".equals(selected) ? "selected" : "" %>>原料</option>
            <option value="SEMI" <%= "SEMI".equals(selected) ? "selected" : "" %>>半成品</option>
            <option value="FINISHED" <%= "FINISHED".equals(selected) ? "selected" : "" %>>成品</option>
          </select>
        <% } else if (kind == MasterDataDao.ZONES || kind == MasterDataDao.LOCATIONS || kind == MasterDataDao.BATCHES) {
            List<Map<String,Object>> filters = kind == MasterDataDao.ZONES ? warehouses
                    : kind == MasterDataDao.LOCATIONS ? zones : items;
            String selected = String.valueOf(request.getAttribute("filterParent")); %>
          <select name="parent"><option value="">全部<%= kind == MasterDataDao.ZONES ? "仓库" : kind == MasterDataDao.LOCATIONS ? "库区" : "商品" %></option>
            <% if (filters != null) for (Map<String,Object> option : filters) { String oid = String.valueOf(option.get("option_id")); %>
              <option value="<%= h(oid) %>" <%= oid.equals(selected) ? "selected" : "" %>><%= h(option.get("option_label")) %></option>
            <% } %>
          </select>
        <% } %>
        <% if (kind == MasterDataDao.BATCHES) { String selected = String.valueOf(request.getAttribute("filterExpiry")); %>
          <select name="expiry"><option value="">全部有效期</option>
            <option value="expired" <%= "expired".equals(selected) ? "selected" : "" %>>已过期</option>
            <option value="soon" <%= "soon".equals(selected) ? "selected" : "" %>>30天内到期</option>
            <option value="valid" <%= "valid".equals(selected) ? "selected" : "" %>>未过期</option>
          </select>
        <% } %>
        <button type="submit">查询</button><a href="<%= path %>">重置</a>
      </form>
      <% if (rows == null) { %><p class="items-empty">数据库暂时不可用，列表未加载。</p>
      <% } else if (rows.isEmpty()) { %><p class="items-empty">暂无记录。</p>
      <% } else { %>
        <div class="items-table-scroll"><table>
          <thead><tr><th>编号</th><% for (Field field : kind.fields()) { %><th><%= h(field.label()) %></th><% } %>
            <% if (kind == MasterDataDao.ITEMS) { %><th>启用状态</th><% } %><th>操作</th></tr></thead>
          <tbody><% for (Map<String,Object> row : rows) { Object id = row.get(kind.idColumn()); %>
            <tr><td><%= h(id) %></td>
              <% for (Field field : kind.fields()) { %>
                <td><%= h(label(field.type(), row.get(field.column()), warehouses, zones, items)) %></td>
              <% } %>
              <% if (kind == MasterDataDao.ITEMS) { %><td><%= Boolean.TRUE.equals(row.get("enabled")) ? "启用" : "停用" %></td><% } %>
              <td class="master-actions">
                <% if (Auth.admin(request) || kind == MasterDataDao.BATCHES) { %>
                <a href="<%= path %>?edit=<%= h(id) %>">编辑</a>
                <% if (kind == MasterDataDao.ITEMS || kind == MasterDataDao.LOCATIONS) {
                    boolean enabled = Boolean.TRUE.equals(row.get("enabled")); %>
                  <form action="<%= path %>" method="post">
                    <input type="hidden" name="csrf" value="<%= Auth.csrf(request) %>">
                    <input type="hidden" name="action" value="toggle"><input type="hidden" name="id" value="<%= h(id) %>">
                    <input type="hidden" name="enabled" value="<%= enabled ? "0" : "1" %>">
                    <button type="submit"><%= enabled ? "停用" : "启用" %></button>
                  </form>
                <% } %>
                <form action="<%= path %>" method="post" onsubmit="return confirm('确定删除这条资料？被引用的记录不能删除。')">
                  <input type="hidden" name="csrf" value="<%= Auth.csrf(request) %>">
                  <input type="hidden" name="action" value="delete"><input type="hidden" name="id" value="<%= h(id) %>">
                  <button type="submit" class="danger">删除</button>
                </form>
                <% } %>
              </td>
            </tr>
          <% } %></tbody>
        </table></div>
      <% } %>
    </section>
  </main>
</div>
<div id="toast" class="toast" role="status" aria-live="polite" hidden></div>
<script src="<%= request.getContextPath() %>/assets/app.js?v=41"></script>
<script>
const warehouseFilter = document.getElementById('warehouse-filter');
if (warehouseFilter) {
  const zoneSelect = document.querySelector('select[name="zoneId"]');
  const applyZoneFilter = () => {
    for (const option of zoneSelect.options) {
      if (!option.value) continue;
      option.hidden = !!warehouseFilter.value && option.dataset.parent !== warehouseFilter.value;
    }
    if (zoneSelect.selectedOptions.length && zoneSelect.selectedOptions[0].hidden) zoneSelect.value = '';
  };
  warehouseFilter.addEventListener('change', applyZoneFilter);
}
</script>
<script src="assets/suite.js?v=41"></script></body>
</html>

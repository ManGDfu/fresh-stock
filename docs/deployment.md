# 鲜序 · 预制菜库存管理系统

## 启动与部署

运行环境为 Windows、PowerShell、JDK 21、Tomcat 9、SQL Server、Microsoft JDBC Driver 13.6。使用 javax.servlet 接口。工程在 Tomcat 9.0.123 上验证。ECharts 使用本地资源。

### 已有本机数据库

已升级的数据库可直接使用。在项目目录运行 ` .\start.ps1`，按终端提示输入数据库运行账号密码。浏览器打开 http://127.0.0.1:18081/prepared-food-stock/ ，使用系统账号登录。保留启动终端，按 Ctrl+C 停止。同一端口已有服务时先正常停止旧服务。

旧版本首次迁移前请备份原库。工程根目录的database/upgrade.sql只用于已有项目库，由管理员用 SSMS 连接目标实例执行。此前的草稿仍为草稿，需要本人或管理员提交后才能审核。提交课程作业时只附 database/schema.sql。

### 从空库部署

1. 在 SQL Server 开启 TCP/IP，确认服务器地址、端口与数据库名。建立空库“预制菜库存管理系统”，在 SSMS 中选中该库执行database/schema.sql。只执行一次，包含13张业务表、索引、外键、视图、审计触发器和预警同步过程。DDL不带账号密码和业务数据。
2. 由数据库管理员建立独立 SQL 登录名 stock_app，选用强密码。选中上述数据库再执行下方授权内容。源码包中的数据库结构文件不依赖该账号。
3. 设置 JAVA_HOME、CATALINA_HOME，分别指向 JDK 和 Tomcat 根目录。若未设置，脚本尝试从 PATH、Program Files 下的 Java 目录和本机常见安装路径查找。优先使用显式环境变量。
4. 默认地址为 127.0.0.1:1433，使用本机实验库。其他环境通过 STOCK_DB_URL 指定完整 SQL Server JDBC URL，用 STOCK_DB_USER 指定应用数据库账号，默认 stock_app。stock_app 是数据库登录名，与网页账号不同。没有设置 STOCK_DB_PASSWORD 时，启动脚本通过安全输入获取密码。不要将密码写到源码中。
5. 在 PowerShell 运行下列命令。启动脚本按当前源码重新打包、部署及检查数据库结构。首次登录会创建首位系统管理员，然后可在用户管理中创建库管员。空库依次维护商品、仓库、库区、库位、批次，办理入库并过账后即可查询实存。

```powershell
.\check-db.ps1
.\build.ps1
.\start.ps1
```

### 应用账号授权

```sql
IF USER_ID('stock_app') IS NULL CREATE USER stock_app FOR LOGIN stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.item TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.warehouse TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.warehouse_zone TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.location TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.item_batch TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.sys_user TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.inventory TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.stock_document TO stock_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.stock_document_line TO stock_app;
GRANT SELECT ON dbo.operation_log TO stock_app;
GRANT SELECT ON dbo.stock_flow TO stock_app;
GRANT SELECT,INSERT,UPDATE ON dbo.count_task TO stock_app;
GRANT SELECT,INSERT,UPDATE ON dbo.count_line TO stock_app;
GRANT SELECT,INSERT,UPDATE ON dbo.alert_case TO stock_app;
GRANT EXECUTE ON dbo.sync_risks TO stock_app;
```

## 业务流程

- 管理员维护账号及所有资料，审核特殊业务、红冲、查询操作记录。库管员可维护批次、查询其他资料、办理普通单据并发起特殊业务。本人或管理员能编辑和取消草稿。普通单由本人或管理员过账，特殊单必须由管理员审核。管理员也可以审核自己提交的特殊单。
- 普通入库与出库先保存草稿，核对详情再确认过账。普通出库选择商品、仓库和需求量后，可按到期日从近到远分配批次。过期、尚未生产、停用和无存量的记录不参与推荐，超过30行需要分单。若库存发生变化，过账时再次检查。
- 退货、调拨、损耗和手工盘点调整先保存草稿，再提交审核。审核通过时在同一事务内更新库存及单据状态。驳回须填写原因，修改并重新提交。调拨产生转出与转入两条流水。数量使用三位小数。
- 盘点任务按创建时有正库存的批次库位生成，可限定仓库、库区和商品。录入实盘数及原因后，仅差异行形成待审核调整单。账实相符直接完成。已驳回任务从盘点任务页面重填。账面已变化时取消任务重新生成。需要登记原来无库存的盘盈时，使用手工盘点调整。
- 过账记录不可直接编辑。管理员可在单据详情填写原因，按原单净变化生成一次全单红冲。冲销后不能出现负库存。已有后续盘点的记录须通过重新盘点处理。详情支持互查原单和红冲单。
- 库存查询可按商品、批次、库位和仓库查阅，批次时间轴展示已过账明细。收发报表按商品分别核算期初、增加、减少、净变化和期末，包含调拨两端、红冲和盘点调整。报表支持打印及 CSV 导出。
- 低库存按全仓未过期库存与安全库存比较。临期为距到期日0至7天，8至30天为提醒。打开预警页、过账或红冲时同步预警，风险消失自动结束。处理人可补充说明及相关单号。库存仍有余量时，由临期转过期会结束旧预警并生成新预警。历史从启用该功能起累计。库位占用达到85%提供调拨提示。
- 工作台按正库存批次去重，通知按库位与批次组合统计。趋势图默认展示普通入库、普通出库、损耗单据数。单品结存会计入全部已过账变动。按 Ctrl+K 搜索，单击库位查看明细。抽屉式表单用于新增及编辑基础资料。
- database/examples/activity.sql、database/examples/catalog.sql、database/examples/movements.sql 仅供开发演示，不作为纯 DDL 提交。启动网站不会重新导入。

## MVC 导读

- 控制层在 src/main/java/cn/edu/stock/controller。web.xml 注册路由，AuthFilter 统一处理会话和 CSRF。
- 以损耗为例，DocumentsServlet 接收明细，StockService 负责合并行、审核、版本校验与过账事务，DocumentDao 查询明细、校验资料并锁定库存。部分事务 SQL 直接由业务服务执行，Sql 提供参数绑定及查询结果。库存流水由 stock_flow 视图生成，业务查询只统计 POSTED。
- View.page 转发到 WEB-INF/views/layout.jsp，加载 form.jsp、detail.jsp、documents.jsp 等视图。库存查询和工作台通过受保护的 overview-data 读取 DashboardDao 查询结果，records.js、board.js 用于筛选和图表。
- 用户管理由 AccountServlet、UserService 和 UserDao 处理。CountServlet、CountService 和 CountDao 对应盘点。预警由 AlertsServlet、AlertDao 和数据库同步过程处理。基础资料继续使用 master.jsp。

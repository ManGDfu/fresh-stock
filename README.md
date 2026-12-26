# 鲜序 · 预制菜库存管理系统

鲜序按商品、批次和库位记录库存变化。库管员可以从工作台定位临期批次，查看库存流水，再进入单据或盘点页面处理差异。

## 浏览工作台

直接打开 [index.html](index.html) 即可体验仓库筛选、趋势图、库位状态和损耗分析。静态页面使用独立的示例数据，不连接数据库，不保存业务操作。

在 GitHub 仓库的 Settings → Pages 中选择 GitHub Actions，推送到 main 或手动运行 Publish read-only preview。工作流只发布首页、preview 目录和指定的前端资源。仓库子路径下也可以使用相对链接。请保留隐藏的 .github 目录。

## 运行完整系统

Windows 环境需要 JDK 21、Tomcat 9 和 SQL Server。可用 JAVA_HOME 和 CATALINA_HOME 指定安装目录。首次安装请按[部署说明](docs/deployment.md)建库并设置运行账号。已有当前版本数据库时，在工程根目录运行以下命令。

```powershell
.\start.ps1
```

启动脚本构建 WAR 并运行本地 Tomcat。打开 [本机系统](http://127.0.0.1:18081/prepared-food-stock/)，保留终端，按 Ctrl+C 停止。单独构建用 `./build.ps1`，检查连接用 `./check-db.ps1`。

## 工程结构

| 目录 | 用途 |
| --- | --- |
| src/main/java/cn/edu/stock | Servlet 控制器、过滤器、业务服务、实体、JDBC 数据访问 |
| src/main/webapp | JSP 视图、静态资源和运行依赖 |
| database | 空库结构、已有库升级、授权和可选示例数据 |
| preview | GitHub Pages 的独立数据和交互 |
| docs | [部署与业务流程](docs/deployment.md)、[测试说明](docs/testing.md) |

课程提交时 SQL 文件仅保留 database/schema.sql。不要将 target、日志、数据库备份、密码及本地配置提交到仓库。示例脚本只适合独立测试库。

第三方组件包括 Apache Tomcat Servlet API、Microsoft JDBC Driver for SQL Server 和 [Apache ECharts](src/main/webapp/assets/echarts.LICENSE.txt)，各组件遵循原许可。

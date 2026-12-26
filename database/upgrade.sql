SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
-- 在 SSMS 中以 sysadmin 或本数据库 db_owner 账号执行；不要使用日常运行账号 stock_app。
-- 可重复执行；保留已有的 dbo.item 商品和数据。
USE [预制菜库存管理系统];

-- 整个文件是同一批次。权限不足时立即停止，避免出现连续的建表和授权错误。
IF ISNULL(IS_SRVROLEMEMBER(N'sysadmin'), 0) <> 1
   AND ISNULL(IS_MEMBER(N'db_owner'), 0) <> 1
BEGIN
    THROW 51000, N'数据库升级需要 sysadmin 或本数据库 db_owner 权限。请在 SSMS 中改用管理员连接执行，不要使用 stock_app。', 1;
END;

IF OBJECT_ID(N'dbo.item', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.item (
        item_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_item PRIMARY KEY,
        item_name NVARCHAR(80) NOT NULL,
        item_type VARCHAR(20) NOT NULL,
        specification NVARCHAR(80) NOT NULL,
        unit NVARCHAR(10) NOT NULL,
        safety_stock DECIMAL(12,3) NOT NULL CONSTRAINT DF_item_safety_stock DEFAULT (0),
        CONSTRAINT CK_item_type CHECK (item_type IN ('RAW','SEMI','FINISHED')),
        CONSTRAINT CK_item_safety_stock CHECK (safety_stock >= 0)
    );
END;
IF COL_LENGTH(N'dbo.item', N'enabled') IS NULL
    ALTER TABLE dbo.item ADD enabled BIT NOT NULL CONSTRAINT DF_item_enabled DEFAULT (1);
IF OBJECT_ID(N'dbo.warehouse', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.warehouse (
        warehouse_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_warehouse PRIMARY KEY,
        warehouse_name NVARCHAR(60) NOT NULL,
        address NVARCHAR(200) NULL,
        CONSTRAINT UQ_warehouse_name UNIQUE (warehouse_name)
    );
END;
IF OBJECT_ID(N'dbo.warehouse_zone', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.warehouse_zone (
        zone_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_warehouse_zone PRIMARY KEY,
        warehouse_id BIGINT NOT NULL,
        zone_name NVARCHAR(60) NOT NULL,
        temperature_type VARCHAR(20) NOT NULL,
        CONSTRAINT FK_zone_warehouse FOREIGN KEY (warehouse_id) REFERENCES dbo.warehouse(warehouse_id),
        CONSTRAINT UQ_zone_name UNIQUE (warehouse_id, zone_name),
        CONSTRAINT CK_zone_temperature CHECK (temperature_type IN ('AMBIENT','CHILLED','FROZEN'))
    );
END;
IF OBJECT_ID(N'dbo.location', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.location (
        location_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_location PRIMARY KEY,
        zone_id BIGINT NOT NULL,
        location_code NVARCHAR(40) NOT NULL,
        enabled BIT NOT NULL CONSTRAINT DF_location_enabled DEFAULT (1),
        CONSTRAINT FK_location_zone FOREIGN KEY (zone_id) REFERENCES dbo.warehouse_zone(zone_id),
        CONSTRAINT UQ_location_code UNIQUE (zone_id, location_code)
    );
END;
IF OBJECT_ID(N'dbo.item_batch', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.item_batch (
        batch_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_item_batch PRIMARY KEY,
        item_id BIGINT NOT NULL,
        batch_no NVARCHAR(50) NOT NULL,
        production_date DATE NOT NULL,
        expiry_date DATE NOT NULL,
        CONSTRAINT FK_batch_item FOREIGN KEY (item_id) REFERENCES dbo.item(item_id),
        CONSTRAINT UQ_batch_no UNIQUE (item_id, batch_no),
        CONSTRAINT CK_batch_dates CHECK (expiry_date >= production_date)
    );
END;
IF OBJECT_ID(N'dbo.sys_user', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.sys_user (
        user_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_sys_user PRIMARY KEY,
        username NVARCHAR(40) NOT NULL CONSTRAINT UQ_sys_user_name UNIQUE,
        password_hash VARCHAR(255) NOT NULL,
        real_name NVARCHAR(40) NOT NULL,
        role VARCHAR(20) NOT NULL CONSTRAINT CK_sys_user_role CHECK (role IN ('ADMIN','KEEPER')),
        enabled BIT NOT NULL CONSTRAINT DF_sys_user_enabled DEFAULT (1)
    );
END;
IF OBJECT_ID(N'dbo.inventory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.inventory (
        inventory_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_inventory PRIMARY KEY,
        batch_id BIGINT NOT NULL CONSTRAINT FK_inventory_batch REFERENCES dbo.item_batch(batch_id),
        location_id BIGINT NOT NULL CONSTRAINT FK_inventory_location REFERENCES dbo.location(location_id),
        quantity DECIMAL(12,3) NOT NULL CONSTRAINT DF_inventory_quantity DEFAULT (0),
        CONSTRAINT UQ_inventory_batch_location UNIQUE (batch_id,location_id),
        CONSTRAINT CK_inventory_quantity CHECK (quantity >= 0)
    );
END;
IF OBJECT_ID(N'dbo.stock_document', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.stock_document (
        document_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_stock_document PRIMARY KEY,
        document_no VARCHAR(40) NOT NULL CONSTRAINT UQ_stock_document_no UNIQUE,
        document_type VARCHAR(10) NOT NULL CONSTRAINT CK_stock_document_type CHECK (document_type IN ('IN','OUT','LOSS')),
        occurred_at DATETIME2(0) NOT NULL CONSTRAINT DF_stock_document_time DEFAULT (SYSDATETIME()),
        status VARCHAR(10) NOT NULL CONSTRAINT DF_stock_document_status DEFAULT ('DRAFT')
            CONSTRAINT CK_stock_document_status CHECK (status IN ('DRAFT','POSTED','CANCELLED')),
        operator_id BIGINT NOT NULL CONSTRAINT FK_stock_document_user REFERENCES dbo.sys_user(user_id),
        remark NVARCHAR(200) NULL
    );
END;
IF OBJECT_ID(N'dbo.stock_document_line', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.stock_document_line (
        line_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_stock_document_line PRIMARY KEY,
        document_id BIGINT NOT NULL CONSTRAINT FK_stock_line_document REFERENCES dbo.stock_document(document_id),
        inventory_id BIGINT NOT NULL CONSTRAINT FK_stock_line_inventory REFERENCES dbo.inventory(inventory_id),
        quantity DECIMAL(12,3) NOT NULL CONSTRAINT CK_stock_line_quantity CHECK (quantity > 0),
        CONSTRAINT UQ_stock_line_inventory UNIQUE (document_id,inventory_id)
    );
END;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_stock_document_time' AND object_id=OBJECT_ID(N'dbo.stock_document'))
    CREATE INDEX IX_stock_document_time ON dbo.stock_document(occurred_at,document_type,status);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_item_batch_expiry' AND object_id=OBJECT_ID(N'dbo.item_batch'))
    CREATE INDEX IX_item_batch_expiry ON dbo.item_batch(expiry_date);
IF USER_ID(N'stock_app') IS NULL
BEGIN
    IF SUSER_ID(N'stock_app') IS NULL
        THROW 51001, N'未找到 SQL Server 登录名 stock_app。请先创建网站运行账号。', 1;
    EXEC(N'CREATE USER stock_app FOR LOGIN stock_app');
END;










SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH('dbo.item','storage_type') IS NULL
 ALTER TABLE dbo.item ADD storage_type VARCHAR(20) NOT NULL DEFAULT 'ANY' CHECK(storage_type IN ('ANY','AMBIENT','CHILLED','FROZEN'));
IF COL_LENGTH('dbo.stock_document','reviewer_id') IS NULL
 ALTER TABLE dbo.stock_document ADD reviewer_id BIGINT NULL REFERENCES dbo.sys_user(user_id), revision INT NOT NULL DEFAULT 0;
IF COL_LENGTH('dbo.stock_document_line','target_id') IS NULL
 ALTER TABLE dbo.stock_document_line ADD target_id BIGINT NULL REFERENCES dbo.inventory(inventory_id), book_qty DECIMAL(12,3) NULL, actual_qty DECIMAL(12,3) NULL;
ALTER TABLE dbo.stock_document DROP CONSTRAINT CK_stock_document_type;
ALTER TABLE dbo.stock_document ADD CONSTRAINT CK_stock_document_type CHECK(document_type IN ('IN','OUT','LOSS','MOVE','COUNT','RETURN','REVERSAL'));
IF OBJECT_ID('dbo.operation_log') IS NULL
 CREATE TABLE dbo.operation_log(log_id BIGINT IDENTITY PRIMARY KEY, changed_at DATETIME2 DEFAULT SYSDATETIME(),actor NVARCHAR(128), entity NVARCHAR(50),record_id BIGINT,before_data NVARCHAR(MAX),after_data NVARCHAR(MAX));

EXEC(N'CREATE OR ALTER VIEW dbo.stock_flow AS
 SELECT line_id,document_id,inventory_id,CASE WHEN actual_qty IS NOT NULL THEN actual_qty-book_qty WHEN d.document_type IN (''IN'',''RETURN'') THEN quantity ELSE -quantity END delta
 FROM dbo.stock_document_line l JOIN (SELECT document_id AS id,document_type FROM dbo.stock_document) d ON d.id=l.document_id
 UNION ALL SELECT line_id,document_id,target_id,quantity FROM dbo.stock_document_line WHERE target_id IS NOT NULL');

EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_item ON dbo.item AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''item'',COALESCE(i.item_id,d.item_id),
 CASE WHEN d.item_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.item_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.item_id=d.item_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_warehouse ON dbo.warehouse AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''warehouse'',COALESCE(i.warehouse_id,d.warehouse_id),
 CASE WHEN d.warehouse_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.warehouse_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.warehouse_id=d.warehouse_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_warehouse_zone ON dbo.warehouse_zone AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''warehouse_zone'',COALESCE(i.zone_id,d.zone_id),
 CASE WHEN d.zone_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.zone_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.zone_id=d.zone_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_location ON dbo.location AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''location'',COALESCE(i.location_id,d.location_id),
 CASE WHEN d.location_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.location_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.location_id=d.location_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_item_batch ON dbo.item_batch AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''item_batch'',COALESCE(i.batch_id,d.batch_id),
 CASE WHEN d.batch_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.batch_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.batch_id=d.batch_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_stock_document ON dbo.stock_document AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''stock_document'',COALESCE(i.document_id,d.document_id),
 CASE WHEN d.document_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.document_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.document_id=d.document_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_stock_document_line ON dbo.stock_document_line AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''stock_document_line'',COALESCE(i.line_id,d.line_id),
 CASE WHEN d.line_id IS NOT NULL THEN (SELECT d.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.line_id IS NOT NULL THEN (SELECT i.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.line_id=d.line_id;
END');
EXEC(N'CREATE OR ALTER TRIGGER dbo.audit_sys_user ON dbo.sys_user AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.operation_log(actor,entity,record_id,before_data,after_data)
 SELECT COALESCE(CONVERT(nvarchar(128),SESSION_CONTEXT(N''actor'')),ORIGINAL_LOGIN()),N''sys_user'',COALESCE(i.user_id,d.user_id),
 CASE WHEN d.user_id IS NOT NULL THEN (SELECT d.user_id,d.username,d.real_name,d.role,d.enabled FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.user_id IS NOT NULL THEN (SELECT i.user_id,i.username,i.real_name,i.role,i.enabled FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.user_id=d.user_id;
END');
ALTER TABLE dbo.stock_document DROP CONSTRAINT CK_stock_document_status;
ALTER TABLE dbo.stock_document ADD CONSTRAINT CK_stock_document_status CHECK(status IN ('DRAFT','PENDING','REJECTED','POSTED','CANCELLED'));
IF COL_LENGTH('dbo.stock_document','submitted_at') IS NULL
 ALTER TABLE dbo.stock_document ADD submitted_at datetime2, reviewed_at datetime2, rejection nvarchar(200),
 reversed_id bigint REFERENCES dbo.stock_document(document_id);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name='UX_reversal' AND object_id=OBJECT_ID('dbo.stock_document'))
 EXEC(N'CREATE UNIQUE INDEX UX_reversal ON dbo.stock_document(reversed_id) WHERE reversed_id IS NOT NULL');
IF OBJECT_ID('dbo.count_task') IS NULL
 CREATE TABLE dbo.count_task(task_id bigint IDENTITY PRIMARY KEY,created_at datetime2 DEFAULT SYSDATETIME(),owner_id bigint NOT NULL REFERENCES dbo.sys_user(user_id),
 scope_name nvarchar(250) NOT NULL,document_id bigint REFERENCES dbo.stock_document(document_id),finished_at datetime2,note nvarchar(200),cancelled bit NOT NULL DEFAULT 0);
IF OBJECT_ID('dbo.count_line') IS NULL
 CREATE TABLE dbo.count_line(task_id bigint REFERENCES dbo.count_task(task_id),inventory_id bigint REFERENCES dbo.inventory(inventory_id),
 book decimal(12,3) NOT NULL,actual decimal(12,3) CHECK(actual>=0),PRIMARY KEY(task_id,inventory_id));
IF OBJECT_ID('dbo.alert_case') IS NULL
 CREATE TABLE dbo.alert_case(case_id bigint IDENTITY PRIMARY KEY, risk varchar(10) NOT NULL,ref_id bigint NOT NULL,
 description nvarchar(250) NOT NULL,opened_at datetime2 DEFAULT SYSDATETIME(),handler bigint REFERENCES dbo.sys_user(user_id),
 started_at datetime2,note nvarchar(200),document_id bigint REFERENCES dbo.stock_document(document_id),closed_at datetime2);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name='UX_open_case' AND object_id=OBJECT_ID('dbo.alert_case'))
 CREATE UNIQUE INDEX UX_open_case ON dbo.alert_case(risk,ref_id) WHERE closed_at IS NULL;
EXEC(N'CREATE OR ALTER VIEW dbo.live_risk AS
 SELECT ''LOW'' risk,i.item_id ref_id,i.item_name description
 FROM dbo.item i LEFT JOIN dbo.item_batch b ON b.item_id=i.item_id LEFT JOIN dbo.inventory v ON v.batch_id=b.batch_id
 WHERE i.enabled=1 GROUP BY i.item_id,i.item_name,i.safety_stock
 HAVING COALESCE(SUM(CASE WHEN b.expiry_date>=CAST(GETDATE() AS date) THEN v.quantity ELSE 0 END),0)<i.safety_stock
 UNION ALL
 SELECT CASE WHEN b.expiry_date<CAST(GETDATE() AS date) THEN ''EXPIRED'' ELSE ''SOON'' END,v.inventory_id,
 CONCAT(i.item_name,N'' / '',b.batch_no,N'' / '',l.location_code)
 FROM dbo.inventory v JOIN dbo.item_batch b ON b.batch_id=v.batch_id JOIN dbo.item i ON i.item_id=b.item_id JOIN dbo.location l ON l.location_id=v.location_id
 WHERE v.quantity>0 AND b.expiry_date<=DATEADD(day,7,CAST(GETDATE() AS date))');
EXEC(N'CREATE OR ALTER PROCEDURE dbo.sync_risks AS
BEGIN
 SET NOCOUNT ON;
 MERGE dbo.alert_case WITH(HOLDLOCK) AS t USING dbo.live_risk AS s
 ON t.risk=s.risk AND t.ref_id=s.ref_id AND t.closed_at IS NULL
 WHEN NOT MATCHED BY TARGET THEN INSERT(risk,ref_id,description) VALUES(s.risk,s.ref_id,s.description)
 WHEN NOT MATCHED BY SOURCE AND t.closed_at IS NULL THEN UPDATE SET closed_at=SYSDATETIME();
END');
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
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.item') AND name='UX_item_spec')
 CREATE UNIQUE INDEX UX_item_spec ON dbo.item(item_name,item_type,specification);
COMMIT;

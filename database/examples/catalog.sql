-- 鲜序基础资料演示数据。先执行database/upgrade.sql，再执行本文件。
-- 保留已有资料；按名称/规格或业务编码补充缺失记录，重复执行不会重复导入。
-- 只导入基础资料，不写入库存余额与出入库单。
USE [预制菜库存管理系统];
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @SeedItem TABLE (
    item_name NVARCHAR(80), item_type VARCHAR(20), specification NVARCHAR(80),
    unit NVARCHAR(10), safety_stock DECIMAL(12,3)
);
INSERT INTO @SeedItem VALUES
    (N'去骨鸡腿肉','RAW',N'冷藏1kg/袋',N'千克',30),
    (N'牛腩块','RAW',N'冷冻1kg/袋',N'千克',25),
    (N'猪里脊','RAW',N'冷藏1kg/袋',N'千克',25),
    (N'番茄','RAW',N'鲜品5kg/箱',N'千克',40),
    (N'土豆','RAW',N'鲜品10kg/袋',N'千克',50),
    (N'胡萝卜','RAW',N'鲜品5kg/箱',N'千克',25),
    (N'洋葱','RAW',N'鲜品5kg/箱',N'千克',25),
    (N'西兰花','RAW',N'鲜品2kg/箱',N'千克',20),
    (N'玉米粒','RAW',N'冷冻1kg/袋',N'千克',20),
    (N'青豆','RAW',N'冷冻1kg/袋',N'千克',20),
    (N'大米','RAW',N'25kg/袋',N'千克',100),
    (N'面条','RAW',N'2kg/袋',N'千克',30),
    (N'腌制鸡腿肉','SEMI',N'1kg/袋',N'袋',20),
    (N'焯水牛腩','SEMI',N'1kg/袋',N'袋',18),
    (N'番茄酱底','SEMI',N'500g/袋',N'袋',25),
    (N'去皮土豆块','SEMI',N'1kg/袋',N'袋',20),
    (N'调味肉末','SEMI',N'500g/袋',N'袋',20),
    (N'熟米饭','SEMI',N'1kg/袋',N'袋',30),
    (N'冷冻混合蔬菜','SEMI',N'1kg/袋',N'袋',20),
    (N'咖喱酱包','SEMI',N'200g/袋',N'袋',30),
    (N'鸡汤底','SEMI',N'1kg/袋',N'袋',18),
    (N'面条坯','SEMI',N'1kg/袋',N'袋',18),
    (N'番茄牛腩饭','FINISHED',N'500g/盒',N'盒',20),
    (N'宫保鸡丁饭','FINISHED',N'500g/盒',N'盒',20),
    (N'黑椒牛肉饭','FINISHED',N'500g/盒',N'盒',20),
    (N'咖喱鸡肉饭','FINISHED',N'500g/盒',N'盒',20),
    (N'鱼香肉丝饭','FINISHED',N'500g/盒',N'盒',20),
    (N'香煎鸡腿饭','FINISHED',N'500g/盒',N'盒',20),
    (N'红烧狮子头饭','FINISHED',N'500g/盒',N'盒',20),
    (N'糖醋里脊饭','FINISHED',N'500g/盒',N'盒',20),
    (N'意式番茄肉酱面','FINISHED',N'450g/盒',N'盒',20),
    (N'咖喱牛肉饭','FINISHED',N'500g/盒',N'盒',20);

DECLARE @SeedWarehouse TABLE (warehouse_name NVARCHAR(60), address NVARCHAR(200));
INSERT INTO @SeedWarehouse VALUES
    (N'原料常温仓',N'厂区一号楼一层'),
    (N'原料冷链仓',N'厂区一号楼冷链区'),
    (N'半成品加工仓',N'厂区二号楼一层'),
    (N'成品配送仓',N'厂区三号楼发货区');

DECLARE @SeedZone TABLE (
    warehouse_name NVARCHAR(60), zone_name NVARCHAR(60), temperature_type VARCHAR(20)
);
INSERT INTO @SeedZone VALUES
    (N'原料常温仓',N'常温原料区','AMBIENT'),
    (N'原料常温仓',N'包材区','AMBIENT'),
    (N'原料常温仓',N'调味料区','AMBIENT'),
    (N'原料冷链仓',N'冷藏肉类区','CHILLED'),
    (N'原料冷链仓',N'冷冻肉类区','FROZEN'),
    (N'原料冷链仓',N'冷藏蔬菜区','CHILLED'),
    (N'半成品加工仓',N'半成品冷藏区','CHILLED'),
    (N'半成品加工仓',N'半成品冷冻区','FROZEN'),
    (N'半成品加工仓',N'待检区','CHILLED'),
    (N'成品配送仓',N'成品冷藏区','CHILLED'),
    (N'成品配送仓',N'成品冷冻区','FROZEN'),
    (N'成品配送仓',N'发货暂存区','CHILLED');

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.item (item_name,item_type,specification,unit,safety_stock)
    SELECT s.item_name,s.item_type,s.specification,s.unit,s.safety_stock
    FROM @SeedItem AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.item AS i
        WHERE i.item_name=s.item_name AND i.specification=s.specification
    );

    INSERT INTO dbo.warehouse (warehouse_name,address)
    SELECT s.warehouse_name,s.address FROM @SeedWarehouse AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.warehouse AS w WHERE w.warehouse_name=s.warehouse_name
    );

    INSERT INTO dbo.warehouse_zone (warehouse_id,zone_name,temperature_type)
    SELECT w.warehouse_id,s.zone_name,s.temperature_type
    FROM @SeedZone AS s
    JOIN dbo.warehouse AS w ON w.warehouse_name=s.warehouse_name
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.warehouse_zone AS z
        WHERE z.warehouse_id=w.warehouse_id AND z.zone_name=s.zone_name
    );

    INSERT INTO dbo.location (zone_id,location_code,enabled)
    SELECT z.zone_id,c.location_code,1
    FROM @SeedZone AS s
    JOIN dbo.warehouse AS w ON w.warehouse_name=s.warehouse_name
    JOIN dbo.warehouse_zone AS z ON z.warehouse_id=w.warehouse_id AND z.zone_name=s.zone_name
    CROSS JOIN (VALUES (N'L01'),(N'L02'),(N'L03'),(N'L04'),(N'L05'),(N'L06')) AS c(location_code)
    WHERE (c.location_code<=N'L04'
           OR (s.warehouse_name=N'原料冷链仓' AND c.location_code=N'L05')
           OR (s.warehouse_name=N'成品配送仓' AND c.location_code IN (N'L05',N'L06')))
    AND NOT EXISTS (
        SELECT 1 FROM dbo.location AS l
        WHERE l.zone_id=z.zone_id AND l.location_code=c.location_code
    );

    ;WITH selected_item AS (
        SELECT i.item_id, ROW_NUMBER() OVER (ORDER BY i.item_id) AS row_no
        FROM dbo.item AS i
        WHERE i.enabled=1 AND EXISTS (
            SELECT 1 FROM @SeedItem AS s
            WHERE s.item_name=i.item_name AND s.specification=i.specification
        )
        AND i.item_id=(
            SELECT MIN(i2.item_id) FROM dbo.item AS i2
            WHERE i2.item_name=i.item_name AND i2.specification=i.specification
        )
    )
    INSERT INTO dbo.item_batch (item_id,batch_no,production_date,expiry_date)
    SELECT i.item_id,b.batch_no,
           DATEADD(day,b.production_offset,CONVERT(date,GETDATE())),
           DATEADD(day,CASE
               WHEN b.batch_no=N'YS-DEMO-B' THEN 180
               WHEN i.row_no % 6=0 THEN -7
               WHEN i.row_no % 6=1 THEN 14
               ELSE 90 END,CONVERT(date,GETDATE()))
    FROM selected_item AS i
    CROSS JOIN (VALUES (N'YS-DEMO-A',-120),(N'YS-DEMO-B',-45)) AS b(batch_no,production_offset)
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.item_batch AS existing
        WHERE existing.item_id=i.item_id AND existing.batch_no=b.batch_no
    );

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'商品' AS 资料类别,COUNT_BIG(*) AS 当前条数 FROM dbo.item
UNION ALL SELECT N'仓库',COUNT_BIG(*) FROM dbo.warehouse
UNION ALL SELECT N'库区',COUNT_BIG(*) FROM dbo.warehouse_zone
UNION ALL SELECT N'库位',COUNT_BIG(*) FROM dbo.location
UNION ALL SELECT N'批次',COUNT_BIG(*) FROM dbo.item_batch;

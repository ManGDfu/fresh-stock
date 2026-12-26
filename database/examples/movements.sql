-- 在已导入的 YS-DEMO 商品批次上生成随机数量的演示业务单据。
-- 每笔数量先进入单据明细，再随单据过账更新库存；不直接给库存表赋初始余额。
-- 整批在同一事务内完成；重复执行时发现本批次单据便停止，避免库存叠加。
USE [预制菜库存管理系统];
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM dbo.stock_document WITH (UPDLOCK,HOLDLOCK)
               WHERE document_no LIKE 'DEMO-STOCK-20261130-%')
    BEGIN
        PRINT N'本批演示出入库单已存在，未重复增加库存。';
        COMMIT TRANSACTION;
        RETURN;
    END;

    DECLARE @operator_id BIGINT = (
        SELECT TOP (1) user_id FROM dbo.sys_user
        WHERE role='ADMIN' AND enabled=1 ORDER BY user_id
    );
    IF @operator_id IS NULL
    BEGIN
        THROW 51010, N'请先在网页创建并启用管理员账号，再导入演示库存。', 1;
    END;

    CREATE TABLE #seed_lines (
        row_no INT NOT NULL,
        batch_id BIGINT NOT NULL PRIMARY KEY,
        location_id BIGINT NOT NULL,
        expiry_date DATE NOT NULL,
        quantity DECIMAL(12,3) NOT NULL
    );

    INSERT INTO #seed_lines(row_no,batch_id,location_id,expiry_date,quantity)
    SELECT ROW_NUMBER() OVER (ORDER BY b.batch_id), b.batch_id, place.location_id,
           b.expiry_date,
           CASE WHEN i.unit=N'千克'
                THEN CAST(((CHECKSUM(NEWID()) & 2147483647) % 150 + 10) * 0.25 AS DECIMAL(12,3))
                ELSE CAST((CHECKSUM(NEWID()) & 2147483647) % 45 + 10 AS DECIMAL(12,3))
           END
    FROM dbo.item_batch AS b
    JOIN dbo.item AS i ON i.item_id=b.item_id
    CROSS APPLY (
        SELECT TOP (1) l.location_id
        FROM dbo.location AS l
        JOIN dbo.warehouse_zone AS z ON z.zone_id=l.zone_id
        JOIN dbo.warehouse AS w ON w.warehouse_id=z.warehouse_id
        WHERE l.enabled=1 AND (
            (i.item_type='FINISHED' AND w.warehouse_name=N'成品配送仓' AND z.zone_name IN (N'成品冷藏区',N'成品冷冻区',N'发货暂存区'))
            OR (i.item_type='SEMI' AND w.warehouse_name=N'半成品加工仓'
                AND z.temperature_type=CASE WHEN i.item_name=N'冷冻混合蔬菜' THEN 'FROZEN' ELSE 'CHILLED' END
                AND z.zone_name<>N'待检区')
            OR (i.item_type='RAW' AND w.warehouse_name=N'原料冷链仓'
                AND z.temperature_type=CASE WHEN i.item_name IN (N'牛腩块',N'玉米粒',N'青豆') THEN 'FROZEN' ELSE 'CHILLED' END
                AND i.item_name IN (N'去骨鸡腿肉',N'牛腩块',N'猪里脊',N'番茄',N'胡萝卜',N'西兰花',N'玉米粒',N'青豆')
                AND (z.zone_name<>N'冷藏肉类区' OR i.item_name IN (N'去骨鸡腿肉',N'猪里脊'))
                AND (z.zone_name<>N'冷藏蔬菜区' OR i.item_name IN (N'番茄',N'胡萝卜',N'西兰花')))
            OR (i.item_type='RAW' AND w.warehouse_name=N'原料常温仓' AND z.zone_name=N'常温原料区'
                AND i.item_name IN (N'土豆',N'洋葱',N'大米',N'面条'))
        )
        ORDER BY NEWID()
    ) AS place
    WHERE i.enabled=1 AND b.batch_no IN (N'YS-DEMO-A',N'YS-DEMO-B');

    IF (SELECT COUNT(*) FROM #seed_lines)<>64
    BEGIN
        THROW 51011, N'预期的64个演示批次或相应库位不完整，已取消导入。', 1;
    END;

    INSERT INTO dbo.inventory(batch_id,location_id,quantity)
    SELECT s.batch_id,s.location_id,0
    FROM #seed_lines AS s
    WHERE NOT EXISTS (SELECT 1 FROM dbo.inventory AS i WITH (UPDLOCK,HOLDLOCK)
                      WHERE i.batch_id=s.batch_id AND i.location_id=s.location_id);

    DECLARE @group INT=0, @document_id BIGINT, @line_count INT;
    WHILE @group<3
    BEGIN
        INSERT INTO dbo.stock_document(document_no,document_type,operator_id,remark)
        VALUES (CONCAT('DEMO-STOCK-20261130-IN-',@group+1),'IN',@operator_id,
                N'演示数据：按商品批次随机生成数量的入库单');
        SET @document_id=SCOPE_IDENTITY();

        INSERT INTO dbo.stock_document_line(document_id,inventory_id,quantity)
        SELECT @document_id,i.inventory_id,s.quantity
        FROM #seed_lines AS s
        JOIN dbo.inventory AS i ON i.batch_id=s.batch_id AND i.location_id=s.location_id
        WHERE (s.row_no-1)/24=@group;
        SET @line_count=@@ROWCOUNT;
        IF @line_count=0 OR @line_count>30
        BEGIN
            THROW 51012, N'入库单明细数量无效，已取消导入。', 1;
        END;

        UPDATE i SET i.quantity=i.quantity+s.quantity
        FROM dbo.inventory AS i
        JOIN #seed_lines AS s ON s.batch_id=i.batch_id AND s.location_id=i.location_id
        WHERE (s.row_no-1)/24=@group;
        IF @@ROWCOUNT<>@line_count
        BEGIN
            THROW 51013, N'入库过账数量不一致，已取消导入。', 1;
        END;

        UPDATE dbo.stock_document SET status='POSTED',occurred_at=SYSDATETIME()
        WHERE document_id=@document_id AND status='DRAFT';
        IF @@ROWCOUNT<>1
        BEGIN
            THROW 51014, N'入库单未能过账，已取消导入。', 1;
        END;
        SET @group=@group+1;
    END;

    -- 少量普通出库用于验证库存扣减与工作台出库趋势，只取未过期批次。
    SELECT TOP (8) i.inventory_id,
           CAST(s.quantity * ((CHECKSUM(NEWID()) & 2147483647) % 16 + 10) / 100 AS DECIMAL(12,3)) AS quantity
    INTO #out_lines
    FROM #seed_lines AS s
    JOIN dbo.inventory AS i ON i.batch_id=s.batch_id AND i.location_id=s.location_id
    WHERE s.expiry_date>=CAST(GETDATE() AS DATE)
    ORDER BY NEWID();
    IF (SELECT COUNT(*) FROM #out_lines)<>8
    BEGIN
        THROW 51015, N'可出库批次不足，已取消导入。', 1;
    END;

    INSERT INTO dbo.stock_document(document_no,document_type,operator_id,remark)
    VALUES ('DEMO-STOCK-20261130-OUT','OUT',@operator_id,N'演示数据：少量随机出库');
    SET @document_id=SCOPE_IDENTITY();
    INSERT INTO dbo.stock_document_line(document_id,inventory_id,quantity)
    SELECT @document_id,inventory_id,quantity FROM #out_lines;
    UPDATE i SET i.quantity=i.quantity-o.quantity
    FROM dbo.inventory AS i JOIN #out_lines AS o ON o.inventory_id=i.inventory_id
    WHERE i.quantity>=o.quantity;
    IF @@ROWCOUNT<>8
    BEGIN
        THROW 51016, N'出库库存不足，已取消导入。', 1;
    END;
    UPDATE dbo.stock_document SET status='POSTED',occurred_at=SYSDATETIME()
    WHERE document_id=@document_id AND status='DRAFT';

    -- 少量过期批次以损耗出库处理，保留剩余量供过期预警演示。
    SELECT TOP (2) i.inventory_id,CAST(s.quantity*0.2 AS DECIMAL(12,3)) AS quantity
    INTO #loss_lines
    FROM #seed_lines AS s
    JOIN dbo.inventory AS i ON i.batch_id=s.batch_id AND i.location_id=s.location_id
    WHERE s.expiry_date<CAST(GETDATE() AS DATE)
    ORDER BY NEWID();
    IF EXISTS (SELECT 1 FROM #loss_lines)
    BEGIN
        INSERT INTO dbo.stock_document(document_no,document_type,operator_id,remark)
        VALUES ('DEMO-STOCK-20261130-LOSS','LOSS',@operator_id,N'演示数据：过期批次损耗处理');
        SET @document_id=SCOPE_IDENTITY();
        INSERT INTO dbo.stock_document_line(document_id,inventory_id,quantity)
        SELECT @document_id,inventory_id,quantity FROM #loss_lines;
        UPDATE i SET i.quantity=i.quantity-l.quantity
        FROM dbo.inventory AS i JOIN #loss_lines AS l ON l.inventory_id=i.inventory_id
        WHERE i.quantity>=l.quantity;
        IF @@ROWCOUNT<>(SELECT COUNT(*) FROM #loss_lines)
        BEGIN
            THROW 51017, N'损耗出库库存不足，已取消导入。', 1;
        END;
        UPDATE dbo.stock_document SET status='POSTED',occurred_at=SYSDATETIME()
        WHERE document_id=@document_id AND status='DRAFT';
    END;

    COMMIT TRANSACTION;
    SELECT document_type,COUNT(*) AS posted_documents
    FROM dbo.stock_document
    WHERE document_no LIKE 'DEMO-STOCK-20261130-%' AND status='POSTED'
    GROUP BY document_type;
    SELECT COUNT(*) AS positive_inventory_rows FROM dbo.inventory WHERE quantity>0;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- 仅新增 FX90 系列。测试时将 @preview 改为 1，整批回滚。
USE [预制菜库存管理系统];
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @preview bit=0,@day date=GETDATE(),@now datetime2=SYSDATETIME();
BEGIN TRANSACTION;
IF EXISTS(SELECT 1 FROM dbo.stock_document WITH(UPDLOCK,HOLDLOCK) WHERE document_no LIKE 'FX90-%')
BEGIN
 PRINT N'已存在 FX90 演示单据，跳过导入';ROLLBACK;RETURN;
END;
DECLARE @admin bigint=(SELECT MIN(user_id) FROM sys_user WHERE enabled=1 AND role='ADMIN'),@keeper bigint=(SELECT MIN(user_id) FROM sys_user WHERE enabled=1 AND role='KEEPER');
SET @keeper=ISNULL(@keeper,@admin);
IF @admin IS NULL THROW 51001,N'请先建立管理员',1;
EXEC sys.sp_set_session_context @key=N'actor',@value=N'批量导入 FX90';
CREATE TABLE #sku(n int,name nvarchar(80),zone nvarchar(60));
INSERT #sku VALUES
(1,N'糙米',N'常温原料区'),
(2,N'黑米',N'常温原料区'),
(3,N'小米',N'常温原料区'),
(4,N'红豆',N'常温原料区'),
(5,N'玉米淀粉',N'常温原料区'),
(6,N'白砂糖',N'调味料区'),
(7,N'食用盐',N'调味料区'),
(8,N'孜然粉',N'调味料区'),
(9,N'黑胡椒粉',N'调味料区'),
(10,N'辣椒粉',N'调味料区'),
(11,N'冷冻鸡翅',N'冷冻肉类区'),
(12,N'冷冻虾仁',N'冷冻肉类区'),
(13,N'冷冻鱼片',N'冷冻肉类区'),
(14,N'冷冻牛肉卷',N'冷冻肉类区'),
(15,N'冷冻猪排',N'冷冻肉类区'),
(16,N'生菜',N'冷藏蔬菜区'),
(17,N'菠菜',N'冷藏蔬菜区'),
(18,N'青椒',N'冷藏蔬菜区'),
(19,N'杏鲍菇',N'冷藏蔬菜区'),
(20,N'娃娃菜',N'冷藏蔬菜区'),
(21,N'黑椒牛柳',N'半成品冷冻区'),
(22,N'腌制猪排',N'半成品冷冻区'),
(23,N'奥尔良翅中',N'半成品冷冻区'),
(24,N'裹粉虾球',N'半成品冷冻区'),
(25,N'香煎肉饼',N'半成品冷冻区'),
(26,N'调味鸡丁',N'半成品冷冻区'),
(27,N'酸菜鱼片',N'半成品冷冻区'),
(28,N'手工肉丸',N'半成品冷冻区'),
(29,N'鸡肉馄饨',N'半成品冷冻区'),
(30,N'香菇肉馅',N'半成品冷冻区'),
(31,N'麻婆豆腐饭',N'成品冷冻区'),
(32,N'香菇滑鸡饭',N'成品冷冻区'),
(33,N'照烧鸡排饭',N'成品冷冻区'),
(34,N'梅菜扣肉饭',N'成品冷冻区'),
(35,N'台式卤肉饭',N'成品冷冻区'),
(36,N'藤椒鸡肉饭',N'成品冷冻区'),
(37,N'酸菜鱼饭',N'成品冷冻区'),
(38,N'菌菇鸡汤',N'成品冷冻区'),
(39,N'土豆炖牛肉',N'成品冷冻区'),
(40,N'虾仁炒饭',N'成品冷冻区');
UPDATE #sku SET zone=N'半成品冷藏区' WHERE n IN(21,22,26,27);
UPDATE #sku SET zone=N'成品冷藏区' WHERE n IN(32,35,38,39);
IF EXISTS(SELECT 1 FROM #sku s JOIN item i ON s.name=i.item_name) THROW 51002,N'商品名称重复，已中止',1;
INSERT location(zone_id,location_code,enabled)
SELECT zone_id,CONCAT('FX90-',zone_id,'-',n),1 FROM warehouse_zone CROSS JOIN (VALUES(1),(2),(3))x(n);
INSERT item(item_name,item_type,specification,unit,safety_stock,storage_type)
SELECT name,CASE WHEN n<=20 THEN 'RAW' WHEN n<=30 THEN 'SEMI' ELSE 'FINISHED' END,
CASE WHEN n<=20 THEN N'1kg/袋' WHEN n<=30 THEN N'800g/袋' ELSE N'450g/盒' END,CASE WHEN n<=30 THEN N'袋' ELSE N'盒' END,CASE WHEN n%6=0 THEN 145 ELSE 42 END,temperature_type
FROM #sku JOIN warehouse_zone ON zone_name=zone;
;WITH places AS (SELECT zone_name,l.location_id,ROW_NUMBER() OVER(PARTITION BY z.zone_id ORDER BY l.location_id) rn,COUNT(*) OVER(PARTITION BY z.zone_id) cnt FROM location l JOIN warehouse_zone z ON l.zone_id=z.zone_id WHERE enabled=1)
SELECT n,k,i.item_id,a.location_id src,b.location_id dest,CONCAT('FX90-',n,'-',k) code,
CASE WHEN k=0 AND n<6 THEN 0 WHEN k=5 AND n<7 THEN 89 ELSE k*15+ABS(CHECKSUM(NEWID())%15) END startday,
CASE WHEN s.zone LIKE N'%冷藏%' THEN 14 WHEN n<=10 THEN 150 ELSE 105 END life
INTO #b FROM #sku s JOIN item i ON i.item_name=s.name CROSS JOIN (VALUES(0),(1),(2),(3),(4),(5))x(k)
JOIN places a ON a.zone_name=s.zone AND a.rn=1+(n*5+k)%a.cnt JOIN places b ON b.zone_name=s.zone AND b.rn=1+a.rn%a.cnt;
IF (SELECT COUNT(*) FROM #b)<>240 THROW 51003,N'请检查库区名称及启用库位',1;
UPDATE #b SET life=89-startday+(n%6) WHERE k=5 AND n BETWEEN 7 AND 13;
UPDATE #b SET life=86-startday WHERE k=4 AND n BETWEEN 14 AND 17;
INSERT item_batch(item_id,batch_no,production_date,expiry_date) SELECT item_id,code,DATEADD(day,startday-89,@day),DATEADD(day,startday-89+life,@day) FROM #b;
INSERT inventory(batch_id,location_id,quantity)
SELECT batch_id,src,0 FROM #b JOIN item_batch ON batch_no=code UNION ALL SELECT batch_id,dest,0 FROM #b JOIN item_batch ON batch_no=code WHERE (n+k)%4=0;
SELECT b.*,i.inventory_id inv,t.inventory_id target,40+ABS(CHECKSUM(NEWID())%65) qty INTO #work FROM #b b JOIN item_batch x ON x.batch_no=b.code JOIN inventory i ON i.batch_id=x.batch_id AND i.location_id=src LEFT JOIN inventory t ON t.batch_id=x.batch_id AND t.location_id=dest;
SELECT CONCAT('FX90-',n,'-',k,'-',seq) no,inv,CASE WHEN typ='MOVE' THEN target END target_id,typ,amount,
CASE WHEN typ='COUNT' THEN qty END book,CASE WHEN typ='COUNT' THEN qty+CASE WHEN n%2=0 THEN 2 ELSE -2 END END actual,
DATEADD(minute,CASE WHEN startday+offsetday=89 THEN 0 ELSE 360 END +seq*25+ABS(CHECKSUM(NEWID())%22),CAST(DATEADD(day,startday+offsetday-89,@day) AS datetime2)) dt,
CASE WHEN seq=9 THEN 'DRAFT' ELSE 'POSTED' END status,
CASE WHEN typ='LOSS' THEN CHOOSE(1+n%5,N'包装破损',N'搬运损坏',N'质量异常',N'储存异常',N'到期报废') WHEN typ='COUNT' THEN N'周期盘点' WHEN typ='RETURN' THEN N'验收合格退货' ELSE N'日常作业' END reason
INTO #event FROM #work CROSS APPLY (SELECT LEAST(89-startday,life,12) span) sp
CROSS APPLY (VALUES
(1,'IN',qty,0,1),
(2,'COUNT',2,0,IIF((n+k)%7=0,1,0)),
(3,'IN',12+n%12,span/4,IIF(n%3<>0,1,0)),
(4,'OUT',qty/3,span/2,1),
(5,'MOVE',4,span/2,IIF(target IS NULL,0,1)),
(6,'RETURN',3,span*2/3,IIF((n+k)%9=0,1,0)),
(7,'OUT',qty/3,span*3/4,1),
(8,'LOSS',2,CASE WHEN n%5=4 THEN life+1 ELSE span END,IIF((n+k)%5=0 AND (n%5<>4 OR life+startday<89),1,0)),
(9,CASE n%4 WHEN 0 THEN 'LOSS' WHEN 1 THEN 'IN' WHEN 2 THEN 'OUT' ELSE 'RETURN' END,2,89-startday,IIF(k=5 AND n<=12 AND life+startday>=89,1,0))
)e(seq,typ,amount,offsetday,useit) WHERE useit=1;
UPDATE #event SET dt=DATEADD(second,-1,@now) WHERE dt>@now;
INSERT stock_document(document_no,document_type,occurred_at,status,operator_id,remark,reviewer_id)
SELECT no,typ,dt,status,@keeper,reason,IIF(status='POSTED',@admin,NULL) FROM #event ORDER BY dt,no;
INSERT stock_document_line(document_id,inventory_id,quantity,target_id,book_qty,actual_qty)
SELECT d.document_id,inv,amount,target_id,book,actual FROM #event e JOIN stock_document d ON document_no=no;
;WITH flow AS (SELECT inventory_id,SUM(delta) balance FROM stock_flow f JOIN stock_document d ON f.document_id=d.document_id WHERE document_no LIKE 'FX90-%' AND status='POSTED' GROUP BY inventory_id)
UPDATE i SET quantity=balance FROM inventory i JOIN flow ON i.inventory_id=flow.inventory_id;
IF EXISTS(SELECT 1 FROM inventory i JOIN item_batch b ON i.batch_id=b.batch_id JOIN item it ON it.item_id=b.item_id JOIN location l ON l.location_id=i.location_id JOIN warehouse_zone z ON z.zone_id=l.zone_id WHERE batch_no LIKE 'FX90-%' AND it.storage_type<>z.temperature_type) THROW 51004,N'温区异常',1;
IF EXISTS(SELECT 1 FROM (SELECT SUM(delta) OVER(PARTITION BY inventory_id ORDER BY occurred_at,d.document_id) bal FROM stock_flow f JOIN stock_document d ON f.document_id=d.document_id WHERE status='POSTED' AND document_no LIKE 'FX90-%') x WHERE bal<0) THROW 51005,N'历史结存异常',1;
SELECT typ,status,COUNT(*) total FROM #event GROUP BY typ,status;
IF @preview=1 ROLLBACK ELSE COMMIT;

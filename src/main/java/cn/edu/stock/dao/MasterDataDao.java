package cn.edu.stock.dao;

import cn.edu.stock.util.Database;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.Date;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 基础资料的参数化数据库操作。表名和列名仅来自本类的固定配置。 */
public class MasterDataDao {
    public record Field(String key, String label, String column, String type, int max, boolean required) { }
    public record Kind(String slug, String title, String table, String idColumn, String searchColumn,
                       List<Field> fields) { }

    public static final Kind ITEMS = new Kind("items", "商品资料", "dbo.item", "item_id", "item_name", List.of(
            new Field("itemName", "商品名称", "item_name", "text", 80, true),
            new Field("itemType", "商品类型", "item_type", "itemType", 20, true),
            new Field("specification", "商品规格", "specification", "text", 80, true),
            new Field("unit", "计量单位", "unit", "text", 10, true),
            new Field("storageType","储存温区","storage_type","temperature",20,true),
            new Field("safetyStock", "安全库存", "safety_stock", "decimal", 0, true)));
    public static final Kind WAREHOUSES = new Kind("warehouses", "仓库资料", "dbo.warehouse", "warehouse_id", "warehouse_name", List.of(
            new Field("warehouseName", "仓库名称", "warehouse_name", "text", 60, true),
            new Field("address", "仓库地址", "address", "text", 200, false)));
    public static final Kind ZONES = new Kind("zones", "库区资料", "dbo.warehouse_zone", "zone_id", "zone_name", List.of(
            new Field("warehouseId", "所属仓库", "warehouse_id", "warehouse", 0, true),
            new Field("zoneName", "库区名称", "zone_name", "text", 60, true),
            new Field("temperatureType", "温区类型", "temperature_type", "temperature", 20, true)));
    public static final Kind LOCATIONS = new Kind("locations", "库位资料", "dbo.location", "location_id", "location_code", List.of(
            new Field("zoneId", "所属库区", "zone_id", "zone", 0, true),
            new Field("locationCode", "库位编码", "location_code", "text", 40, true),
            new Field("enabled", "启用状态", "enabled", "boolean", 0, true)));
    public static final Kind BATCHES = new Kind("batches", "商品批次", "dbo.item_batch", "batch_id", "batch_no", List.of(
            new Field("itemId", "所属商品", "item_id", "item", 0, true),
            new Field("batchNo", "批次号", "batch_no", "text", 50, true),
            new Field("productionDate", "生产日期", "production_date", "date", 0, true),
            new Field("expiryDate", "到期日期", "expiry_date", "date", 0, true)));
    public static final List<Kind> KINDS = List.of(ITEMS, WAREHOUSES, ZONES, LOCATIONS, BATCHES);

    public static Kind kind(String slug) {
        for (Kind kind : KINDS) if (kind.slug().equals(slug)) return kind;
        return null;
    }

    public List<Map<String, Object>> findAll(Kind kind, String query, String type, Long parent, String expiry,String enabled)
            throws SQLException {
        StringBuilder sql = new StringBuilder("SELECT * FROM " + kind.table() + " WHERE 1=1");
        List<Object> parameters = new ArrayList<>();
        if((kind==ITEMS||kind==LOCATIONS)&&("1".equals(enabled)||"0".equals(enabled))){
            sql.append(" AND enabled=?");parameters.add(Integer.valueOf(enabled));
        }
        if (query != null && !query.isBlank()) {
            sql.append(" AND ").append(kind.searchColumn()).append(" LIKE ?");
            parameters.add("%" + query.trim() + "%");
        }
        if (kind == ITEMS && type != null && !type.isBlank()) {
            sql.append(" AND item_type = ?");
            parameters.add(type);
        }
        if (parent != null && (kind == ZONES || kind == LOCATIONS || kind == BATCHES)) {
            sql.append(" AND ").append(kind == ZONES ? "warehouse_id" : kind == LOCATIONS ? "zone_id" : "item_id")
                    .append(" = ?");
            parameters.add(parent);
        }
        if (kind == BATCHES && expiry != null) {
            switch (expiry) {
                case "expired" -> sql.append(" AND expiry_date < CAST(GETDATE() AS date)");
                case "soon" -> sql.append(" AND expiry_date BETWEEN CAST(GETDATE() AS date) AND DATEADD(day, 30, CAST(GETDATE() AS date))");
                case "valid" -> sql.append(" AND expiry_date >= CAST(GETDATE() AS date)");
                default -> { }
            }
        }
        sql.append(" ORDER BY ").append(kind.idColumn()).append(" DESC");
        try (Connection connection = Database.connect(); PreparedStatement statement = connection.prepareStatement(sql.toString())) {
            for (int i = 0; i < parameters.size(); i++) {
                if (parameters.get(i) instanceof Long value) statement.setLong(i + 1, value);
                else statement.setString(i + 1, String.valueOf(parameters.get(i)));
            }
            try (ResultSet result = statement.executeQuery()) { return rows(result); }
        }
    }

    public Map<String, Object> find(Kind kind, long id) throws SQLException {
        try (Connection connection = Database.connect(); PreparedStatement statement = connection.prepareStatement(
                "SELECT * FROM " + kind.table() + " WHERE " + kind.idColumn() + " = ?")) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) {
                List<Map<String, Object>> found = rows(result);
                return found.isEmpty() ? null : found.get(0);
            }
        }
    }

    public List<Map<String, Object>> options(Kind kind) throws SQLException {
        String sql;
        if (kind == ITEMS) {
            sql = "SELECT item_id AS option_id, item_name AS option_label, enabled AS option_enabled "
                    + "FROM dbo.item ORDER BY item_name";
        } else if (kind == WAREHOUSES) {
            sql = "SELECT warehouse_id AS option_id, warehouse_name AS option_label "
                    + "FROM dbo.warehouse ORDER BY warehouse_name";
        } else {
            sql = "SELECT z.zone_id AS option_id, w.warehouse_name + N' / ' + z.zone_name AS option_label, "
                    + "z.warehouse_id AS option_parent FROM dbo.warehouse_zone z "
                    + "JOIN dbo.warehouse w ON w.warehouse_id=z.warehouse_id "
                    + "ORDER BY w.warehouse_name, z.zone_name";
        }
        try (Connection connection = Database.connect(); PreparedStatement statement = connection.prepareStatement(sql);
             ResultSet result = statement.executeQuery()) { return rows(result); }
    }

    public void save(Kind kind, Long id, Map<String, String> values) throws SQLException {
        try(Connection connection=Database.connect()){save(connection,kind,id,values);}
    }
    public void save(Connection connection,Kind kind,Long id,Map<String,String> values)throws SQLException{
        StringBuilder sql = new StringBuilder();
        if (id == null) {
            sql.append("INSERT INTO ").append(kind.table()).append(" (");
            for (int i = 0; i < kind.fields().size(); i++) {
                if (i > 0) sql.append(", ");
                sql.append(kind.fields().get(i).column());
            }
            sql.append(") VALUES (").append("?, ".repeat(kind.fields().size() - 1)).append("?)");
        } else {
            sql.append("UPDATE ").append(kind.table()).append(" SET ");
            for (int i = 0; i < kind.fields().size(); i++) {
                if (i > 0) sql.append(", ");
                sql.append(kind.fields().get(i).column()).append(" = ?");
            }
            sql.append(" WHERE ").append(kind.idColumn()).append(" = ?");
        }
        { if (id != null) validateLockedFields(connection, kind, id, values);
            if (kind == BATCHES && (id == null || !sameForeignKey(connection, kind, id, "item_id", values.get("itemId")))
                    && !exists(connection, "SELECT 1 FROM dbo.item WHERE item_id = ? AND enabled = 1",
                            Long.parseLong(values.get("itemId")), "dbo.item")) {
                throw new SQLException("只能为启用的商品创建批次。");
            }
            try (PreparedStatement statement = connection.prepareStatement(sql.toString())) {
                int position = 1;
                for (Field field : kind.fields()) {
                    String value = values.get(field.key());
                    switch (field.type()) {
                        case "warehouse", "zone", "item" -> statement.setLong(position, Long.parseLong(value));
                        case "decimal" -> statement.setBigDecimal(position, new BigDecimal(value));
                        case "date" -> statement.setDate(position, Date.valueOf(value));
                        case "boolean" -> statement.setBoolean(position, "1".equals(value));
                        default -> statement.setString(position, value);
                    }
                    position++;
                }
                if (id != null) statement.setLong(position, id);
                int changed = statement.executeUpdate();
                if (id != null && changed == 0) throw new SQLException("记录不存在或已被删除。");
            }
        }
    }

    public void delete(Kind kind, long id) throws SQLException {
        try (Connection connection = Database.connect(); PreparedStatement statement = connection.prepareStatement(
                "DELETE FROM " + kind.table() + " WHERE " + kind.idColumn() + " = ?")) {
            statement.setLong(1, id);
            if (statement.executeUpdate() == 0) throw new SQLException("记录不存在或已被删除。");
        }
    }

    public void toggle(Kind kind, long id, boolean enabled) throws SQLException {
        if (kind != ITEMS && kind != LOCATIONS) throw new SQLException("此类资料不支持停用。");
        try (Connection connection = Database.connect()) {
            if(kind==ITEMS&&!enabled&&exists(connection,"SELECT 1 FROM dbo.inventory i JOIN dbo.item_batch b ON i.batch_id=b.batch_id WHERE b.item_id=? AND i.quantity>0",id,"dbo.inventory"))throw new SQLException("商品仍有库存，不能停用。");
            if (kind == LOCATIONS && !enabled && exists(connection,
                    "SELECT 1 FROM dbo.inventory WHERE location_id = ? AND quantity > 0", id, "dbo.inventory")) {
                throw new SQLException("库位仍有库存，不能停用。");
            }
            try (PreparedStatement statement = connection.prepareStatement(
                    "UPDATE " + kind.table() + " SET enabled = ? WHERE " + kind.idColumn() + " = ?")) {
                statement.setBoolean(1, enabled);
                statement.setLong(2, id);
                if (statement.executeUpdate() == 0) throw new SQLException("记录不存在或已被删除。");
            }
        }
    }

    private void validateLockedFields(Connection connection, Kind kind, long id, Map<String, String> values) throws SQLException {
        if (kind == ITEMS && exists(connection, "SELECT 1 FROM dbo.item_batch WHERE item_id = ?", id, "dbo.item_batch")) {
            try (PreparedStatement statement = connection.prepareStatement("SELECT unit FROM dbo.item WHERE item_id = ?")) {
                statement.setLong(1, id);
                try (ResultSet result = statement.executeQuery()) {
                    if (result.next() && !result.getString(1).equals(values.get("unit")))
                        throw new SQLException("商品已有批次，不能修改计量单位。");
                }
            }
        }
        if (kind == ZONES && exists(connection,
                "SELECT 1 FROM dbo.inventory i JOIN dbo.location l ON l.location_id=i.location_id WHERE l.zone_id=? AND i.quantity>0",
                id, "dbo.inventory")) {
            try (PreparedStatement statement = connection.prepareStatement(
                    "SELECT warehouse_id, temperature_type FROM dbo.warehouse_zone WHERE zone_id = ?")) {
                statement.setLong(1, id);
                try (ResultSet result = statement.executeQuery()) {
                    if (result.next() && (result.getLong(1) != Long.parseLong(values.get("warehouseId"))
                            || !result.getString(2).equals(values.get("temperatureType"))))
                        throw new SQLException("库区仍有库存，不能变更所属仓库或温区类型。");
                }
            }
        }
        if (kind == LOCATIONS && exists(connection,
                "SELECT 1 FROM dbo.inventory WHERE location_id = ? AND quantity > 0", id, "dbo.inventory")) {
            try (PreparedStatement statement = connection.prepareStatement(
                    "SELECT zone_id FROM dbo.location WHERE location_id = ?")) {
                statement.setLong(1, id);
                try (ResultSet result = statement.executeQuery()) {
                    if (result.next() && (result.getLong(1) != Long.parseLong(values.get("zoneId"))
                            || "0".equals(values.get("enabled"))))
                        throw new SQLException("库位仍有库存，不能移动到其他库区或停用。");
                }
            }
        }
        if (kind == BATCHES && exists(connection,
                "SELECT 1 FROM dbo.stock_document d JOIN dbo.stock_document_line line ON line.document_id=d.document_id "
                + "JOIN dbo.inventory i ON i.inventory_id=line.inventory_id WHERE i.batch_id=? AND d.status='POSTED'",
                id, "dbo.stock_document", "dbo.stock_document_line", "dbo.inventory")) {
            try (PreparedStatement statement = connection.prepareStatement(
                    "SELECT item_id, production_date, expiry_date FROM dbo.item_batch WHERE batch_id = ?")) {
                statement.setLong(1, id);
                try (ResultSet result = statement.executeQuery()) {
                    if (result.next() && (result.getLong(1) != Long.parseLong(values.get("itemId"))
                            || !result.getDate(2).toString().equals(values.get("productionDate"))
                            || !result.getDate(3).toString().equals(values.get("expiryDate"))))
                        throw new SQLException("批次已有过账记录，不能变更商品和生产、到期日期。");
                }
            }
        }
    }

    private boolean sameForeignKey(Connection connection, Kind kind, long id, String column, String proposed) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "SELECT " + column + " FROM " + kind.table() + " WHERE " + kind.idColumn() + " = ?")) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) {
                return result.next() && result.getLong(1) == Long.parseLong(proposed);
            }
        }
    }

    private boolean exists(Connection connection, String sql, long id, String... requiredTables) throws SQLException {
        for (String requiredTable : requiredTables) {
            try (PreparedStatement table = connection.prepareStatement("SELECT OBJECT_ID(?)")) {
                table.setString(1, requiredTable);
                try (ResultSet result = table.executeQuery()) {
                    if (result.next() && result.getObject(1) == null) return false;
                }
            }
        }
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) { return result.next(); }
        }
    }

    private static List<Map<String, Object>> rows(ResultSet result) throws SQLException {
        List<Map<String, Object>> all = new ArrayList<>();
        ResultSetMetaData meta = result.getMetaData();
        while (result.next()) {
            Map<String, Object> row = new LinkedHashMap<>();
            for (int i = 1; i <= meta.getColumnCount(); i++) row.put(meta.getColumnLabel(i), result.getObject(i));
            all.add(row);
        }
        return all;
    }
}

package cn.edu.stock.entity;

/** 库区数据对象。 */
public class WarehouseZone {
    private Long zoneId;
    public Long getZoneId() { return zoneId; }
    public void setZoneId(Long zoneId) { this.zoneId = zoneId; }
    private Long warehouseId;
    public Long getWarehouseId() { return warehouseId; }
    public void setWarehouseId(Long warehouseId) { this.warehouseId = warehouseId; }
    private String zoneName;
    public String getZoneName() { return zoneName; }
    public void setZoneName(String zoneName) { this.zoneName = zoneName; }
    private String temperatureType;
    public String getTemperatureType() { return temperatureType; }
    public void setTemperatureType(String temperatureType) { this.temperatureType = temperatureType; }
}

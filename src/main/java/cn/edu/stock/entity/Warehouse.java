package cn.edu.stock.entity;

/** 仓库数据对象。 */
public class Warehouse {
    private Long warehouseId;
    public Long getWarehouseId() { return warehouseId; }
    public void setWarehouseId(Long warehouseId) { this.warehouseId = warehouseId; }
    private String warehouseName;
    public String getWarehouseName() { return warehouseName; }
    public void setWarehouseName(String warehouseName) { this.warehouseName = warehouseName; }
    private String address;
    public String getAddress() { return address; }
    public void setAddress(String address) { this.address = address; }
}

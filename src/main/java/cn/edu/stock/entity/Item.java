package cn.edu.stock.entity;

/** 商品数据对象。 */
public class Item {
    private Long itemId;
    public Long getItemId() { return itemId; }
    public void setItemId(Long itemId) { this.itemId = itemId; }
    private String itemName;
    public String getItemName() { return itemName; }
    public void setItemName(String itemName) { this.itemName = itemName; }
    private String itemType;
    public String getItemType() { return itemType; }
    public void setItemType(String itemType) { this.itemType = itemType; }
    private String specification;
    public String getSpecification() { return specification; }
    public void setSpecification(String specification) { this.specification = specification; }
    private String unit;
    public String getUnit() { return unit; }
    public void setUnit(String unit) { this.unit = unit; }
    private java.math.BigDecimal safetyStock;
    public java.math.BigDecimal getSafetyStock() { return safetyStock; }
    public void setSafetyStock(java.math.BigDecimal safetyStock) { this.safetyStock = safetyStock; }
}

package cn.edu.stock.entity;

/** 出入库单数据对象。 */
public class StockDocument {
    private Long documentId;
    public Long getDocumentId() { return documentId; }
    public void setDocumentId(Long documentId) { this.documentId = documentId; }
    private String documentNo;
    public String getDocumentNo() { return documentNo; }
    public void setDocumentNo(String documentNo) { this.documentNo = documentNo; }
    private String documentType;
    public String getDocumentType() { return documentType; }
    public void setDocumentType(String documentType) { this.documentType = documentType; }
    private java.time.LocalDateTime occurredAt;
    public java.time.LocalDateTime getOccurredAt() { return occurredAt; }
    public void setOccurredAt(java.time.LocalDateTime occurredAt) { this.occurredAt = occurredAt; }
    private String status;
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    private Long operatorId;
    public Long getOperatorId() { return operatorId; }
    public void setOperatorId(Long operatorId) { this.operatorId = operatorId; }
    private String remark;
    public String getRemark() { return remark; }
    public void setRemark(String remark) { this.remark = remark; }
}

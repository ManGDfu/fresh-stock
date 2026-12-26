package cn.edu.stock.entity;

/** 系统用户数据对象。 */
public class User {
    private Long userId;
    public Long getUserId() { return userId; }
    public void setUserId(Long userId) { this.userId = userId; }
    private String username;
    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }
    private String passwordHash;
    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String passwordHash) { this.passwordHash = passwordHash; }
    private String realName;
    public String getRealName() { return realName; }
    public void setRealName(String realName) { this.realName = realName; }
    private String role;
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    private Integer enabled;
    public Integer getEnabled() { return enabled; }
    public void setEnabled(Integer enabled) { this.enabled = enabled; }
}

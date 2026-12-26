package cn.edu.stock.service;

import cn.edu.stock.dao.MasterDataDao;
import cn.edu.stock.dao.MasterDataDao.Field;
import cn.edu.stock.dao.MasterDataDao.Kind;
import cn.edu.stock.util.Auth;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.LinkedHashMap;
import java.util.Map;
public class MasterDataService {
    public static void validate(Kind kind, Map<String, String> form) {
        for (Field field : kind.fields()) {
            String value = form.get(field.key());
            if (field.required() && value.isEmpty()) throw new IllegalArgumentException("请填写" + field.label() + "。");
            if (field.max() > 0 && value.length() > field.max())
                throw new IllegalArgumentException(field.label() + "不能超过" + field.max() + "个字符。");
            switch (field.type()) {
                case "itemType" -> {
                    if (!("RAW".equals(value) || "SEMI".equals(value) || "FINISHED".equals(value)))
                        throw new IllegalArgumentException("请选择有效的商品类型。");
                }
                case "temperature" -> {
                    if (!(kind==MasterDataDao.ITEMS&&"ANY".equals(value)) && !("AMBIENT".equals(value) || "CHILLED".equals(value) || "FROZEN".equals(value)))
                        throw new IllegalArgumentException("请选择有效的温区类型。");
                }
                case "warehouse", "zone", "item" -> positiveId(value);
                case "decimal" -> {
                    try {
                        BigDecimal number = new BigDecimal(value);
                        if (number.signum() < 0 || number.scale() > 3 || number.precision() - number.scale() > 9)
                            throw new IllegalArgumentException("安全库存最多9位整数、3位小数，且不能为负。");
                    } catch (NumberFormatException exception) {
                        throw new IllegalArgumentException("安全库存应为数字。");
                    }
                }
                case "date" -> {
                    try { LocalDate.parse(value); }
                    catch (DateTimeParseException exception) { throw new IllegalArgumentException(field.label() + "无效。"); }
                }
                case "boolean" -> {
                    if (!("0".equals(value) || "1".equals(value)))
                        throw new IllegalArgumentException("启用状态无效。");
                }
                default -> { }
            }
        }
        if (kind == MasterDataDao.BATCHES) {
            LocalDate production = LocalDate.parse(form.get("productionDate"));
            LocalDate expiry = LocalDate.parse(form.get("expiryDate"));
            if (expiry.isBefore(production)) throw new IllegalArgumentException("到期日期不能早于生产日期。");
        }
    }

    public static long positiveId(String value) {
        try {
            long id = Long.parseLong(value);
            if (id > 0) return id;
        } catch (NumberFormatException ignored) { }
        throw new IllegalArgumentException("编号无效。");
    }


    public static void importRows(MasterDataDao dao, Kind kind,String raw)throws SQLException{
        if(raw==null||raw.isBlank())throw new IllegalArgumentException("请粘贴表格内容。");
        String[] lines=raw.replace("\r","").split("\n");
        if(lines.length>500)throw new IllegalArgumentException("每次最多导入500行。");
        try(var c=cn.edu.stock.util.Database.connect()){
            c.setAutoCommit(false);
            int row=0;
            try{
                for(String line:lines){
                    row++;
                    String[] cells=line.split("\t",-1);
                    if(cells.length!=kind.fields().size())throw new IllegalArgumentException("列数不符。");
                    Map<String,String> record=new LinkedHashMap<>();
                    int i=0;
                    for(Field field:kind.fields())record.put(field.key(),cells[i++].trim());
                    validate(kind,record);dao.save(c,kind,null,record);
                }
                c.commit();
            }catch(SQLException|IllegalArgumentException e){
                c.rollback();throw new IllegalArgumentException("第"+row+"行导入失败，整批未保存。"+(e instanceof SQLException?"请检查编号、重复值和关联关系。":e.getMessage()));
            }
        }

    }
}
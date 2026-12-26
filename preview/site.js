// Read-only catalogue for the public site. No network or database connection.
(()=>{
const iso=n=>{
 const date=new Date();date.setDate(date.getDate()+n);
 return [date.getFullYear(),date.getMonth()+1,date.getDate()].map(x=>String(x).padStart(2,'0')).join('-');
};
const stores=['原料常温仓','原料冷链仓','半成品加工仓','成品配送仓'].map((name,i)=>({id:i+1,name}));
const zones=['粮油区','干货区','调料区','肉类冷冻区','水产冷冻区','蔬菜冷藏区','半成品冷藏区','半成品冷冻区','待检区','成品冷藏区','成品冷冻区','发货暂存区'];
const places=Array.from({length:84},(_,n)=>{
 const z=Math.floor(n/7);
 return {id:n+1,wh:Math.floor(z/3)+1,zone:zones[z],zoneId:z+1,code:'ABCDEFGHJKLM'[z]+'0'+(n%7+1),enabled:n!==83,temp:z<3?'AMBIENT':[3,4,7,10].includes(z)?'FROZEN':'CHILLED'};
});
const items='东北大米 菜籽油 香菇 花椒 八角 生抽 鸡腿肉 牛腩 虾仁 鲈鱼片 胡萝卜 青椒 腌制鸡丁 调味鱼片 肉丸 水饺馅 高汤 土豆泥 咖喱牛肉饭 番茄牛腩饭 宫保鸡丁饭 糖醋里脊饭 黑椒鸡排 意式肉酱面'.split(' ').map((name,n)=>({id:n+1,name,unit:n<12?'袋':'盒',kind:n<12?'RAW':n<18?'SEMI':'FINISHED',safety:60+n%4*15,enabled:true}));
const docs=[],flow=[],docScope=[],stock=[],batches=[];
function record(kind,day,qty,b,l,reason){
 const id=docs.length+1;
 docs.push({id,code:kind+'-'+String(id).padStart(4,'0'),day:iso(day),clock:'10:30',state:'POSTED',operatorName:'仓管员',kind,reason});
 flow.push({id,qty,wh:l.wh,loc:l.id,sku:b.sku,batch:b.id});
 docScope.push({id,wh:l.wh});
}
for(let n=0;n<96;n++){
 const i=items[n%24],slot=(i.id-1)%6,round=Math.floor(n/24),w=Math.floor((i.id-1)/6);
 const l=places[w*21+Math.floor(slot/2)*7+(slot%2)*3+round%3];
 const age=90+round*7+slot,days=[-3,3,14,56,88,125,35,62][(i.id+round*3)%8];
 const b={id:n+1,code:'B'+String(n+1).padStart(4,'0'),sku:i.id,days,made:iso(-age),expiry:iso(days)};
 batches.push(b);
 let qty=i.id%5===0?12:30+(n*13)%42;
 record('IN',-87+n*37%55,qty,b,l);
 const loss=n%4===1?2:0;
 if(loss)record('LOSS',-(n*7%30),-loss,b,l,['包装破损','搬运损坏','质量异常','储存异常'][Math.floor(n/4)%7%4]);
 const sold=qty>15?12:5;
 record('OUT',Math.min(days,-((n*13+Math.floor(n/3)*5+n*n)%31)),-sold,b,l);
 qty-=loss+sold;
 if((n%3===0||n%7===0)&&days>=0){record('IN',-((n*n+13*n+Math.floor(n/4))%29),10,b,l);qty+=10}
 stock.push({id:n+1,batch:b.id,loc:l.id,qty});
}
for(const kind of ['LOSS','MOVE','COUNT','IN','OUT','IN','RETURN']){
 const id=docs.length+1,l=places[id%18],b=batches.find(b=>stock.some(s=>s.batch===b.id&&s.loc===l.id))||batches[0];
 const s=stock.find(x=>x.batch===b.id);
 const wh=places[s.loc-1].wh;
 docs.push({id,code:kind+'-'+String(id).padStart(4,'0'),day:iso(0),clock:'15:00',state:['IN','OUT'].includes(kind)?'DRAFT':'PENDING',operatorName:'仓管员',kind,mine:true});
 docScope.push({id,wh});flow.push({id,qty:kind==='IN'?5:-2,wh,loc:s.loc,sku:b.sku,batch:b.id})
}
docs.sort((a,b)=>b.day.localeCompare(a.day)||b.id-a.id);
const data={today:iso(0),items,places,stores,batches,stock,docs,flow,docScope,tasks:[]};
const links=[['dashboard','工作台'],['items','商品资料'],['documents','出入库单据'],['inventory','库存查询'],['alerts','效期预警'],['warehouses','仓库资料']];
const sheet=document.querySelector('#preview-sheet'),body=document.querySelector('#preview-content');
const find=(a,id)=>a.find(x=>x.id===+id);
const kinds={IN:'入库',OUT:'普通出库',LOSS:'损耗出库',COUNT:'盘点调整',MOVE:'调拨',RETURN:'退货入库'};
function open(path){
 const u=new URL(path,location.href),key=u.pathname.split('/').pop(),p=u.searchParams;
 if(!key||key==='dashboard'){location.reload();return}
 let title=links.find(x=>x[0]===key)?.[1]||'功能说明';
 const table=(labels,rows)=>'<div class="scroll"><table><thead><tr>'+labels.split(' ').map(x=>'<th>'+x+'</th>').join('')+'</tr></thead><tbody>'+rows.map(row=>'<tr>'+row.map(x=>'<td>'+x+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>'+(rows.length?'':'<p>当前没有匹配记录</p>');
 const q=p.get('q')||'';
 if(key==='items')body.innerHTML=table('商品 类型 单位 安全库存',items.map(x=>[x.name,{RAW:'原料',SEMI:'半成品',FINISHED:'成品'}[x.kind],x.unit,x.safety]));
 else if(key==='warehouses')body.innerHTML=table('仓库 库区 启用库位',stores.map(w=>[w.name,zones.slice(w.id*3-3,w.id*3).join('、'),places.filter(l=>l.enabled&&l.wh===w.id).length]));
 else if(key==='documents'&&!p.has('new')){
 const rows=docs.filter(x=>['id','type','status','from','to','wh'].every(k=>!p.get(k)||(k==='from'?x.day>=p.get(k):k==='to'?x.day<=p.get(k):k==='wh'?find(flow,x.id).wh===+p.get(k):String(x[({type:'kind',status:'state'})[k]||k])===p.get(k))));
 body.innerHTML=table('单号 业务 状态 日期 商品 批次 库位 数量 原因',rows.map(x=>{const r=find(flow,x.id);return [x.code,kinds[x.kind],{POSTED:'已过账',PENDING:'待审核',DRAFT:'草稿'}[x.state],x.day,find(items,r.sku).name,find(batches,r.batch).code,find(places,r.loc).code,r.qty,x.reason||'—']}));
 }else if(['alerts','inventory','batches'].includes(key)){
 const focus=p.get('focus');
 if(focus==='low')body.innerHTML=table('商品 可用 安全库存',items.map(i=>[i.name,stock.filter(s=>{const b=find(batches,s.batch);return b.sku===i.id&&b.days>=0}).reduce((a,s)=>a+s.qty,0),i.safety]).filter(x=>x[1]<x[2]));
 else body.innerHTML=table('商品 批次 仓库 库位 实存 到期日期',stock.flatMap(s=>{
 const b=find(batches,s.batch),l=find(places,s.loc),i=find(items,b.sku);
 if(!(i.name+b.code).includes(q)||p.has('warehouse')&&l.wh!==+p.get('warehouse')||p.has('location')&&s.loc!==+p.get('location'))return [];
 if(key==='alerts'&&!(focus==='expired'?b.days<0:focus==='soon'?b.days>=0&&b.days<=7:b.days<=7))return [];
 return [[i.name,b.code,find(stores,l.wh).name,l.code,s.qty+i.unit,b.expiry]];
 }));
 }else{
 title=p.has('new')?'单据办理流程':'只读展示';
 body.innerHTML='<p>完整系统运行于 Tomcat 和 SQL Server。登录后可选择商品批次和库位、填写数量、保存草稿并提交过账。损耗、调拨、退货和盘点调整需经管理员审核。</p><p>此页面仅展示示例数据，不提交变更。</p>';
 }
 sheet.querySelector('h1').textContent=title;
 if(!sheet.open)sheet.showModal();sheet.scrollTop=0;
}
document.addEventListener('click',e=>{
 const a=e.target.closest('a');if(!a)return;
 e.preventDefault();open(a.getAttribute('href'));
});
window.stockPreview={links,data,open};
})();
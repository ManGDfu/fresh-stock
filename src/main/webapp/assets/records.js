(async()=>{
const root=document.querySelector('#records'),page=root.dataset.section;
try{
const {data,esc:h,admin}=window.fx,d=await data,p=new URLSearchParams(location.search);
const val=k=>p.get(k)||'',tab=val('tab')||'summary',q=val('q').trim().toLowerCase(),wh=+val('warehouse'),loc=+val('location');
const types={IN:'入库',OUT:'普通出库',MOVE:'调拨',LOSS:'损耗出库',RETURN:'退货入库',COUNT:'盘点调整',REVERSAL:'红冲'};
const states={DRAFT:'草稿',PENDING:'待审核',REJECTED:'已驳回',POSTED:'已过账',CANCELLED:'已取消'};
const map=xs=>new Map(xs.map(x=>[x.id,x])),items=map(d.items),batches=map(d.batches),places=map(d.places),stores=map(d.stores),docs=map(d.docs);
const at=id=>{let l=places.get(id);return h(stores.get(l.wh).name+' / '+l.zone+' / '+l.code)};
const fmt=x=>Number(x.toFixed(3)),date=x=>(!val('from')||x.day>=val('from'))&&(!val('to')||x.day<=val('to')),match=s=>s.toLowerCase().includes(q);
const link=(url,title)=>`<a href="${h(url)}">${h(title)}</a>`,doc=x=>link('documents?id='+x.id,x.code),trace=b=>link('inventory?tab=trace&batch='+b.id,b.code);
const grid=(titles,rows)=>`<div class="scroll"><table><thead><tr>${titles.split(' ').map(t=>'<th>'+t+'</th>').join('')}</tr></thead><tbody>${rows.map(r=>'<tr>'+r.map(c=>'<td>'+c+'</td>').join('')+'</tr>').join('')}</tbody></table></div>`;
const tabs=(key,options,active)=>'<div class="linebar tabs2">'+Object.entries(options).map(([k,v])=>`<a class="${active===k?'chosen':''}" href="?${key}=${k}">${v}</a>`).join('')+'</div>';
const select=(k,opts)=>`<select name="${k}">${Object.entries(opts).map(([a,b])=>`<option value="${a}" ${val(k)===a?'selected':''}>${h(b)}</option>`).join('')}</select>`;
const dates=['from','to'].map(k=>`<input type="date" name="${k}" value="${h(val(k))}">`).join(' 至 ');
const filter=(placeholder,extras)=>`<form class="linebar"><input name="q" value="${h(val('q'))}" placeholder="${placeholder}">${extras}<button class="solid">查询</button>${link(page,'重置')}</form>`;
const whSelect=select('warehouse',{'':'全部仓库',...Object.fromEntries(d.stores.map(x=>[x.id,x.name]))});
const inScope=s=>(!loc||loc===s.loc)&&(!wh||places.get(s.loc).wh===wh);
const stock=d.stock.filter(inScope),batchName=b=>items.get(b.sku).name+' '+b.code;
const posted=d.flow.filter(f=>docs.get(f.id).state==='POSTED').sort((a,b)=>docs.get(b.id).day.localeCompare(docs.get(a.id).day)||docs.get(b.id).clock.localeCompare(docs.get(a.id).clock)||b.id-a.id);
const total=(xs)=>fmt(xs.reduce((n,s)=>n+s.qty,0));
const stats=xs=>'<div class="numbers">'+xs.map(([k,v])=>`<div>${h(k)}<b>${h(v)}</b></div>`).join('')+'</div>';
const state=x=>`<span class="tag ${x.state}">${states[x.state]}</span>`;
let body='';
if(page==='documents'){
 const ids=new Set(d.docScope.filter(r=>r.wh===+val('wh')).map(r=>r.id));
 const rows=d.docs.filter(x=>date(x)&&(!val('wh')||ids.has(x.id))&&(!val('type')||val('type')===x.kind)&&(!val('status')||val('status')===x.state)&&(!val('mine')||x.mine)&&match(x.code+' '+x.operatorName));
 body='<div class="linebar"><h1>出入库管理</h1><a class="solid" href="documents?new=1">＋ 新建单据</a><a href="counts">盘点任务</a></div>'+
 tabs('status',{'':'全部',...states},val('status'))+filter('单号或经办人',select('type',{'':'全部业务',...types})+select('mine',{'':'全部人员',1:'仅看我的'})+select('wh',{'':'全部仓库',...Object.fromEntries(d.stores.map(x=>[x.id,x.name]))})+dates+`<input type="hidden" name="status" value="${h(val('status'))}">`)+
 grid('单号 业务类型 时间 经办人 状态 操作',rows.map(x=>[doc(x),`<b class="type ${x.kind}">${types[x.kind]}</b>`,x.day+' '+x.clock,h(x.operatorName),state(x),link('documents?id='+x.id,x.state==='PENDING'&&admin?'审核':'详情')]));
}
if(page==='inventory'){
 body='<div class="linebar"><h1>库存查询</h1><button onclick="print()">打印报表</button></div>'+tabs('tab',{summary:'商品汇总',batches:'批次明细',warehouse:'仓库分布',trace:'批次追溯',ledger:'库存流水',report:'收发报表'},tab);
 body+=filter(tab==='summary'?'商品名称':'商品名称或批次',`<input name="tab" type="hidden" value="${h(tab)}">`+(tab==='trace'?'':whSelect)+(tab==='ledger'||tab==='report'?dates:'')+(loc?`<input name="location" type="hidden" value="${loc}">`:''));
 if(loc&&places.has(loc))body+='<p>当前库位　'+at(loc)+'</p>';
 const detail=stock.filter(s=>match(batchName(batches.get(s.batch))));
 const lots=ss=>grid('商品 批次 到期日 剩余天数 存放位置 实存 操作',ss.map(s=>{let b=batches.get(s.batch),i=items.get(b.sku);return [h(i.name),trace(b),b.expiry,b.days<0?'<b class="warn">已过期</b>':b.days+' 天',at(s.loc),s.qty+' '+h(i.unit),link('documents?new=1&type='+(b.days<0?'LOSS':'OUT')+'&batch='+b.id+'&loc='+s.loc,b.days<0?'损耗处理':'出库')]}));
 if(tab==='summary')body+=grid('商品 规格 实存 可用库存 过期库存 全仓安全库存 操作',d.items.filter(i=>match(i.name)).map(i=>{
 let ss=stock.filter(s=>batches.get(s.batch).sku===i.id),valid=total(ss.filter(s=>batches.get(s.batch).days>=0));
 return [h(i.name),h(i.spec),total(ss)+' '+h(i.unit),valid,fmt(total(ss)-valid),i.safety,link('inventory?tab=batches&q='+encodeURIComponent(i.name)+'&warehouse='+wh,'批次明细')]}));
 if(tab==='batches')body+=lots(detail);
 if(tab==='warehouse')body+=grid('仓库 库区 启用库位 有货库位 在库批次 操作',d.stores.filter(w=>!wh||wh===w.id).map(w=>{
 const ls=d.places.filter(l=>l.wh===w.id),ss=detail.filter(s=>places.get(s.loc).wh===w.id);return [h(w.name),new Set(ls.map(l=>l.zoneId)).size,ls.filter(l=>l.enabled).length,new Set(ss.map(s=>s.loc)).size,new Set(ss.map(s=>s.batch)).size,link('inventory?tab=batches&warehouse='+w.id+'&q='+encodeURIComponent(q),'查看库存')]}));
 if(tab==='trace'){
 const b=batches.get(+val('batch'));
 if(!b)body+=grid('商品 批次 生产日期 到期日期 操作',d.batches.filter(b=>match(batchName(b))).map(b=>[h(items.get(b.sku).name),trace(b),b.made,b.expiry,link('inventory?tab=trace&batch='+b.id,'追溯')]));
 else{
 const ss=d.stock.filter(s=>s.batch===b.id);
 body+='<h2>'+h(batchName(b))+'</h2>'+stats([['生产日期',b.made],['到期日期',b.expiry],['当前实存',total(ss)+' '+items.get(b.sku).unit]])+lots(ss)+'<h2>批次时间轴</h2><div class="timeline">'+(posted.filter(f=>f.batch===b.id).map(f=>{
 let x=docs.get(f.id);return `<article>${x.day} ${x.clock}　<b>${types[x.kind]}　${f.qty>0?'+':''}${f.qty} ${h(items.get(f.sku).unit)}</b>　${at(f.loc)}<br>${doc(x)}　经办人 ${h(x.operatorName)}</article>`}).join('')||'暂无已过账记录')+'</div>';
 }}
 const movements=posted.filter(f=>date(docs.get(f.id))&&inScope(f)&&match(batchName(batches.get(f.batch))));
 if(tab==='ledger')body+=grid('时间 单号 业务 商品 批次 位置 变化 经办人',movements.map(f=>{let x=docs.get(f.id);return [x.day+' '+x.clock,doc(x),types[x.kind],h(items.get(f.sku).name),trace(batches.get(f.batch)),at(f.loc),f.qty+' '+h(items.get(f.sku).unit),h(x.operatorName)]}));
 if(tab==='report')body+=grid('商品 单位 期初 增加 减少 净变化 期末',d.items.filter(i=>match(i.name)||d.batches.some(b=>b.sku===i.id&&match(b.code))).map(i=>{
 const ss=movements.filter(f=>f.sku===i.id),end=fmt(total(detail.filter(s=>batches.get(s.batch).sku===i.id))-total(posted.filter(f=>inScope(f)&&f.sku===i.id&&match(batchName(batches.get(f.batch)))&&val('to')&&docs.get(f.id).day>val('to'))));
 return [h(i.name),h(i.unit),fmt(end-total(ss)),total(ss.filter(s=>s.qty>0)),-total(ss.filter(s=>s.qty<0)),total(ss),end]}));
}
if(page==='alerts'){
 const cases=[...document.querySelector('#cases').content.children].map(x=>x.dataset),month=d.today.slice(0,7);
 const active=cases.filter(x=>!x.closed),names={LOW:'低库存',SOON:'7天内到期',EXPIRED:'已过期'};
 const handle=x=>`<button data-case="${x.id}">${x.closed?'补充记录':x.handler?'更新进度':'开始处理'}</button>`;
 body='<div class="linebar"><h1>预警统计</h1><a href="dashboard?view=analysis&range=14">近14天趋势</a></div>'+stats([['本月新增',cases.filter(x=>x.open.startsWith(month)).length],['本月解决',cases.filter(x=>x.closed.startsWith(month)).length],['未解决',active.length],['处理中',active.filter(x=>x.handler).length]])+tabs('focus',{'':'全部风险',low:'低库存',expired:'已过期',soon:'7天内到期',later:'8–30天',capacity:'库位占用',history:'处理历史'},val('tab')==='history'?'history':val('focus'));
 const distribution=Object.entries(names).map(([key,name])=>{
    const n=active.filter(x=>x.kind===key).length;
    return name+' '+n+' 项（'+(active.length?Math.round(n*100/active.length):0)+'%）';
 });
 body+='<p class="distribution">当前未解决　'+distribution.join('　 · 　')+'</p>';
 const focus=val('tab')==='history'?'history':val('focus');
 if(focus==='history'){
 body+='<p>临期记录 '+cases.filter(x=>x.kind==='SOON').length+' 项，已退出临期区间 '+cases.filter(x=>x.kind==='SOON'&&x.closed).length+' 项。超过到期日且仍有库存的记录转入过期预警。</p>';
 const freq={};for(const x of cases.filter(x=>x.kind==='LOW'))freq[x.ref]=(freq[x.ref]||0)+1;
 body+='<p>低库存发生次数　'+Object.entries(freq).sort((a,b)=>b[1]-a[1]).slice(0,5).map(([id,n])=>h(items.get(+id)?.name||'历史商品')+' · '+n).join('　')+'</p>'+
 grid('预警 对象 发现时间 状态 处理人及时间 说明 关联单据 解决时间 操作',cases.map(x=>[names[x.kind],h(x.name),h(x.open),x.closed?'已解决':x.handler?'处理中':'待处理',h(x.handler+' '+x.start),h(x.note),+x.doc?doc(docs.get(+x.doc)):'—',h(x.closed),handle(x)]));
 }else if(focus==='capacity'){
 body+=grid('仓库 库位占用率 状态 操作',d.stores.map(w=>{const ls=d.places.filter(l=>l.wh===w.id&&l.enabled),n=ls.filter(l=>stock.some(s=>s.loc===l.id)).length,pct=ls.length?Math.round(n*100/ls.length):0;return [h(w.name),pct+'%',pct>=85?'占用较高':'正常',link('inventory?tab=batches&warehouse='+w.id,'查看库位')+'　'+link('documents?new=1&type=MOVE','调拨')]}));
 }else{
 const risks=[];
 for(const x of active.filter(x=>!focus||x.kind.toLowerCase()===focus)){
 const s=stock.find(s=>s.id===+x.ref),b=s&&batches.get(s.batch);
 if(x.kind==='LOW'){const i=items.get(+x.ref);if(!i)continue;
 const avail=total(stock.filter(s=>{let b=batches.get(s.batch);return b.sku===i.id&&b.days>=0}));
 risks.push([avail?'低库存':'零库存',h(i.name),'缺 '+fmt(i.safety-avail)+' '+h(i.unit),x.handler?'处理中':'待处理',link('documents?new=1&type=IN&item='+encodeURIComponent(i.name),'补货')+' '+handle(x)])}
 else if(s)risks.push([names[x.kind],h(x.name),b.expiry+' · '+s.qty+h(items.get(b.sku).unit),x.handler?'处理中':'待处理',link('documents?new=1&type='+(b.days<0?'LOSS':'OUT')+'&batch='+s.batch+'&loc='+s.loc,b.days<0?'损耗':'出库')+' '+handle(x)]);
 }
 if(!focus||focus==='later')for(let s of stock){let b=batches.get(s.batch);if(b.days>7&&b.days<=30)risks.push(['8–30天',h(batchName(b))+' · '+at(s.loc),b.expiry,'提醒',trace(b)])}
 body+=grid('风险 对象 缺口或效期 进度 操作',risks);
 }
 root.onclick=e=>{if(!e.target.dataset.case)return;let x=cases.find(x=>x.id===e.target.dataset.case),dlg=document.querySelector('#handling'),form=dlg.querySelector('form');for(let k of ['id','note','code'])form.elements[k].value=x[k];dlg.showModal()};
}
if(val('to')&&val('from')>val('to'))body='<p class="warn">开始日期不能晚于结束日期。请调整查询区间。</p>'+body.split('<div class="scroll">')[0];
root.innerHTML=body;window.tables();
}catch(err){console.error(err);root.innerHTML='数据暂时不可用，请重新登录或刷新页面。'}
})();
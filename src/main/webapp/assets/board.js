(async()=>{
const root=document.querySelector('#board'),$=s=>root.querySelector(s);
try{
const {data,esc:h,icon,admin,user,mode}=window.fx,d=await data;
const map=xs=>new Map(xs.map(x=>[x.id,x])),items=map(d.items),wh=map(d.stores),places=map(d.places),batches=map(d.batches),docs=map(d.docs);
const kinds={REVERSAL:'红冲',IN:'入库',OUT:'普通出库',LOSS:'损耗出库',COUNT:'盘点调整',MOVE:'库存调拨',RETURN:'退货入库'};
const names=['正常','8–30 天','7 天内','已过期'],colors=['#0ba789','#608ffa','#f4aa48','#ec6261'],fmt=n=>Number(n.toFixed(3)).toLocaleString('zh-CN',{maximumFractionDigits:3});
const iso=n=>new Date(Date.parse(d.today)+n*86400000).toISOString().slice(0,10),opts=xs=>xs.map(([k,v])=>`<option value="${k}">${h(v)}</option>`).join('');
const date=new Date(),analysis=mode==='analysis',href=(type)=>'documents?new=1&type='+type;
const group=x=>x<0?3:x<=7?2:x<=30?1:0;
for(const s of d.stock){s.b=batches.get(s.batch);s.l=places.get(s.loc);s.grade=group(s.b.days)}
const charts=new Map();
function chart(id,o){
 const el=$('#'+id);let c=charts.get(id);
 if(!c){c=echarts.init(el);charts.set(id,c);c.ro=new ResizeObserver(()=>c.resize());c.ro.observe(el)}
 c.setOption({animationDuration:400,textStyle:{fontFamily:'Microsoft YaHei, sans-serif'},...o},true);c.off('click');return c
}
const sheet=(title,html)=>{const el=$('dialog');el.innerHTML=`<button class="close" aria-label="关闭">×</button><h2>${h(title)}</h2>${html}`;el.querySelector('button').onclick=()=>el.close();if(!el.open)el.showModal()};
root.innerHTML=`<div class="greet"><div><h1>${analysis?'数据分析':(date.getHours()<12?'上午好':date.getHours()<18?'下午好':'晚上好')+'，'+h(user)}</h1><small>${d.today}　${date.toLocaleDateString('zh-CN',{weekday:'long'})}　·　更新于 ${date.toTimeString().slice(0,5)}</small></div>
<select id="wh" aria-label="仓库"><option value="">全部仓库</option>${opts(d.stores.map(w=>[w.id,w.name]))}</select>
<a class="soft" href="${href('IN')}">${icon('down')}快速入库</a><a class="soft" href="${href('OUT')}">${icon('up')}快速出库</a><button class="new">＋ 新建单据</button></div>
<div class="metrics"></div>
<div class="hero-grid"><section class="tile hero"><div class="heading"><h2>出入库趋势</h2><select id="range" aria-label="统计周期"><option value="7">近 7 天</option><option value="14">近 14 天</option><option value="30" selected>近 30 天</option><option value="90">近 90 天</option><option value="0">自定义</option></select><select id="shape" aria-label="图表"><option value="line">面积图</option><option value="bar">柱状图</option><option value="balance">结存曲线</option></select></div>
<div class="controls"><select id="kind" aria-label="商品类型"><option value="">全部类型</option><option value="RAW">原料</option><option value="SEMI">半成品</option><option value="FINISHED">成品</option></select>
<select id="sku" aria-label="商品"></select><span id="custom" hidden><input type="date" value="${iso(-29)}" max="${d.today}"><input type="date" value="${d.today}" max="${d.today}"></span><small id="unit"></small></div><div id="trend"></div></section>
<section class="tile queue"><div class="heading"><h2>${admin?'今日待办':'我的待办'}</h2><a href="alerts">预警中心 ›</a></div><div id="tasks"></div></section></div>
<div class="tri"><section class="tile"><h2>在库批次效期</h2><div id="expiry"></div></section><section class="tile"><h2>库位占用率</h2><div id="occupation"></div></section><section class="tile"><div class="heading"><h2>低库存排行</h2><small>安全库存达标率</small></div><div id="low"></div></section></div>
<section id="stores"><div class="heading"><h2>仓库总览</h2><a href="warehouses">仓库资料 ›</a></div><div id="warehouses"></div></section>
<div class="two"><section class="tile"><div class="heading"><h2>损耗原因</h2><select id="lossRange" aria-label="损耗统计周期"><option value="30">近 30 天</option><option value="7">近 7 天</option><option value="90">近 90 天</option><option value="0">全部时间</option></select></div><div class="loss-info"><small id="lossNote"></small></div><div id="loss"></div></section><section class="tile"><div class="heading"><h2>${admin?'近期业务':'我的近期业务'}</h2><a href="documents">全部单据 ›</a></div><div id="recent"></div></section></div>
<dialog></dialog>`;
if(analysis){$('.queue').hidden=true;$('.hero-grid').style.gridTemplateColumns='100%';$('.hero-grid').after($('.two'))}
$('.new').onclick=()=>sheet('新建单据',Object.entries(kinds).map(([k,v])=>`<a class="detail" href="${href(k)}">${v} ${icon('arrow')}</a>`).join(''));
let flow,stock,scope,low,activeDocs;
function trend(){
 const sku=+$('#sku').value,kind=$('#kind').value,range=+$('#range').value,shape=$('#shape').value;
 $('#custom').hidden=!!range;
 const [first,last]=$('#custom').querySelectorAll('input');
 const from=range?iso(1-range):first.value,to=range?d.today:last.value,n=(Date.parse(to)-Date.parse(from))/86400000+1;
 if(!(n>=1&&n<=366)||to>d.today){charts.get('trend')?.clear();$('#unit').textContent='请选择截至今天的 1–366 天';return}
 const dates=Array.from({length:n},(_,i)=>new Date(Date.parse(from)+i*86400000).toISOString().slice(0,10));
 const rows=flow.filter(f=>docs.get(f.id).state==='POSTED'&&(!sku||f.sku===sku)&&(!kind||items.get(f.sku).kind===kind));
 const types=['IN','OUT','LOSS'],per=new Map(),seen=new Set();
 for(const f of rows){const x=docs.get(f.id);if(!sku&&seen.has(f.id))continue;seen.add(f.id);
 const key=x.day+x.kind;per.set(key,(per.get(key)||0)+(sku?Math.abs(f.qty):1))}
 const unit=sku?items.get(sku).unit:'张';$('#unit').textContent=sku?'单位 · '+unit:'单据数 · 张';
 let series=types.map((t,i)=>({name:kinds[t],type:shape==='bar'?'bar':'line',showSymbol:true,symbolSize:n<15?7:4,smooth:.22,lineStyle:{width:2.6,type:i===2?'dashed':'solid'},areaStyle:shape==='line'&&i<2?{color:new echarts.graphic.LinearGradient(0,0,0,1,[{offset:0,color:['#00ad8b47','#548cf544'][i]},{offset:1,color:'#ffffff00'}])}:undefined,data:dates.map(day=>+(per.get(day+t)||0).toFixed(3))}));
 if(shape==='balance'&&sku){
 let qty=stock.filter(s=>s.b.sku===sku).reduce((v,s)=>v+s.qty,0);
 const delta={};for(const f of rows){const day=docs.get(f.id).day;delta[day]=(delta[day]||0)+f.qty;if(day>to)qty-=f.qty}
 const values=dates.slice().reverse().map(day=>{const v=qty;qty-=delta[day]||0;return +v.toFixed(3)}).reverse();
 series=[{type:'line',name:'日末实存',data:values,showSymbol:false,areaStyle:{opacity:.1},markLine:scope?undefined:{symbol:'none',label:{formatter:'安全库存',position:'insideEndTop'},lineStyle:{color:colors[3]},data:[{yAxis:items.get(sku).safety}]}}]
 }
 const c=chart('trend',{color:colors,grid:{top:55,left:9,right:16,bottom:10,containLabel:true},legend:{top:8,left:0,icon:'roundRect',itemWidth:14,itemHeight:7,itemGap:20},tooltip:{trigger:'axis',renderMode:'richText'},xAxis:{type:'category',data:dates,axisTick:{show:false},axisLine:{show:false},axisLabel:{formatter:x=>x.slice(5),color:'#7d8c96',hideOverlap:true}},yAxis:{type:'value',minInterval:sku?0:1,splitLine:{lineStyle:{type:'dashed',color:'#e6eeed'}}},series});
 c.on('click',p=>{const day=dates[p.dataIndex];if(!day)return;
 const ids=new Set(rows.filter(f=>{const x=docs.get(f.id);return x.day===day&&(shape==='balance'||x.kind===types[p.seriesIndex])}).map(f=>f.id));
 sheet(day+' · '+p.seriesName,[...ids].map(id=>docLink(docs.get(id))).join('')||'当天没有对应单据')});
}
function lossReport(){
 const days=Number($('#lossRange').value),from=days?iso(1-days):'0001-01-01';
 const losses=activeDocs.filter(x=>x.kind==='LOSS'&&x.state==='POSTED'&&x.day>=from&&x.day<=d.today),reasons={};
 for(const x of losses){const reason=['包装破损','到期报废','搬运损坏','储存异常','质量异常'].find(r=>x.reason?.includes(r))||'其他';reasons[reason]=(reasons[reason]||0)+1}
 $('#lossNote').textContent=(scope?wh.get(scope).name:'全部仓库')+' · 全部商品 · 已过账 '+losses.length+' 张';
 chart('loss',{title:losses.length?undefined:{text:'当前范围没有已过账损耗单',left:'center',top:'center',textStyle:{fontSize:14,color:'#82948d'}},color:['#ed9962'],grid:{left:8,right:35,bottom:14,top:14,containLabel:true},xAxis:{type:'value',show:!!losses.length,minInterval:1},yAxis:{type:'category',show:!!losses.length,data:Object.keys(reasons)},series:[{type:'bar',barMaxWidth:15,itemStyle:{borderRadius:6},data:Object.values(reasons),label:{show:true,position:'right'}}]}).on('click',e=>sheet(e.name,losses.filter(x=>e.name==='其他'?!/包装破损|到期报废|搬运损坏|储存异常|质量异常/.test(x.reason):x.reason?.includes(e.name)).map(docLink).join('')))
}
function navigate(url){if(window.stockPreview)window.stockPreview.open(url);else location.assign(url)}
function docLink(x){return `<a class="detail" href="documents?id=${x.id}"><b>${kinds[x.kind]}</b><span>${h(x.code)}<small>${h(x.operatorName)} · ${x.day} ${x.clock}</small></span><em>${x.state==='POSTED'?'已过账':x.state==='DRAFT'?'草稿':x.state==='PENDING'?'待审核':x.state==='REJECTED'?'已驳回':'已取消'}</em></a>`}
function choose(){
 const list=d.items.filter(i=>!$('#kind').value||i.kind===$('#kind').value);
 $('#sku').innerHTML='<option value="">全部商品</option>'+opts(list.map(i=>[i.id,i.name]));
 sync()
}
function sync(){if($('#shape').value==='balance'&&!$('#sku').value)$('#sku').selectedIndex=1;trend()}
$('#kind').onchange=choose;$('#sku').onchange=$('#range').onchange=$('#shape').onchange=$('#custom').onchange=sync;

function stockList(rows){
 return rows.slice().sort((a,b)=>a.b.days-b.b.days).map(s=>{
 const i=items.get(s.b.sku),expired=s.grade===3;
 return `<div class="detail"><span>${h(i.name)} · ${fmt(s.qty)} ${h(i.unit)}<small>${h(s.b.code)} · ${s.b.expiry} 到期</small><small>${h(wh.get(s.l.wh).name)} / ${h(s.l.zone)} / ${h(s.l.code)}</small></span><a href="${href(expired?'LOSS':'OUT')}&batch=${s.batch}&loc=${s.loc}">${expired?'损耗处理':'发起出库'} ›</a></div>`
 }).join('')||'当前没有库存记录'
}
function warehouse(w){
 const ls=d.places.filter(l=>l.wh===w.id),cells=ls.map(l=>{
 const ss=d.stock.filter(s=>s.loc===l.id);return {...l,grade:!l.enabled?-2:Math.max(-1,...ss.map(s=>s.grade)),rows:ss}
 });
 const used=cells.filter(l=>l.grade>=0).length,total=ls.filter(l=>l.enabled).length;
 return {...w,cells,used,total,pct:total?Math.round(100*used/total):0}
}
const stores=d.stores.map(warehouse);
function openStore(w){
 const groups=new Set(w.cells.map(l=>l.zone));
 sheet(w.name,`<p>占用 ${w.used}　空闲 ${w.total-w.used}　停用 ${w.cells.length-w.total}</p><div class="keys">${[...names,'空闲','停用'].map((n,i)=>`<span style="--tone:${[...colors,'#dae4e3','#697a7d'][i]}">${n}</span>`).join('')}</div>`+
 [...groups].map(z=>`<h3>${h(z)}</h3><div class="cells">${w.cells.filter(l=>l.zone===z).map(l=>`<button data-loc="${l.id}" data-grade="${l.grade}" style="--tone:${colors[l.grade]||(l.enabled?'#dae4e3':'#697a7d')}" title="${h(l.code)} · ${names[l.grade]||(l.enabled?'空闲':'已停用')}">${h(l.code)}<small>${names[l.grade]||(l.enabled?'空闲':'停用')}</small></button>`).join('')}</div>`).join('')+'<div id="slot">选择库位查看批次与效期</div>');
 root.querySelectorAll('[data-loc]').forEach(btn=>btn.onclick=()=>{
 const l=w.cells.find(l=>l.id===+btn.dataset.loc);
 $('#slot').innerHTML=`<h3>${h(l.code)} · ${{AMBIENT:'常温',CHILLED:'冷藏',FROZEN:'冷冻'}[l.temp]}</h3>`+stockList(l.rows)+`<a href="inventory?tab=batches&location=${l.id}">库存明细 ›</a>`;
 $('#slot').scrollIntoView({block:'nearest'})
 })
}
function render(){
 scope=+$('#wh').value;
 stock=d.stock.filter(s=>!scope||s.l.wh===scope);
 flow=d.flow.filter(f=>!scope||f.wh===scope);
 const ids=new Set(d.docScope.filter(r=>r.wh===scope).map(r=>r.id));activeDocs=scope?d.docs.filter(x=>ids.has(x.id)):d.docs;
 const onHand=new Set(stock.map(s=>s.b.sku)),usable={};
 for(const s of d.stock)if(s.grade<3)usable[s.b.sku]=(usable[s.b.sku]||0)+s.qty;
 low=d.items.filter(i=>i.enabled&&(usable[i.id]||0)<i.safety).map(i=>({...i,qty:usable[i.id]||0,pct:100*(usable[i.id]||0)/i.safety})).sort((a,b)=>a.pct-b.pct);
 const grades=[0,1,2,3].map(g=>stock.filter(s=>s.grade===g)),counts=grades.map(ss=>new Set(ss.map(s=>s.batch)).size),total=counts.reduce((x,y)=>x+y,0);
 const drafts=activeDocs.filter(x=>x.state==='DRAFT'&&(admin||x.mine)),pending=activeDocs.filter(x=>x.state==='PENDING'&&(admin||x.mine)),ordinary=drafts;
 const rejected=activeDocs.filter(x=>x.state==='REJECTED'&&(admin||x.mine)),counting=d.tasks.filter(x=>admin||x.mine);
 const tally=(kind,n)=>activeDocs.filter(x=>x.kind===kind&&x.day===iso(n)&&x.state==='POSTED').length;
 const compare=t=>{let a=tally(t,0),b=tally(t,-1);return b?((a>=b?'↑ ':'↓ ')+Math.abs((a-b)*100/b).toFixed(1)+'% 较昨日'):'昨日无记录'};
 const link=scope?'&wh='+scope:'';
 const metrics=[['在库商品',onHand.size,'种','在库批次 '+total+' 批','items'],['今日入库',tally('IN',0),'单',compare('IN'),'down'],['今日普通出库',tally('OUT',0),'单',compare('OUT'),'up'],['效期预警',counts[3]+counts[2],'批','过期'+counts[3]+'（7天到期'+counts[2]+'）','alerts']];
 for(const [key,c] of charts)if(key.startsWith('mini')){c.ro.disconnect();c.dispose();charts.delete(key)}
 if(!admin)metrics[0]=['今日经办',activeDocs.filter(x=>x.mine&&x.state==='POSTED'&&x.day===d.today).length,'单','我的草稿 '+drafts.length+' 张','documents'];
 $('.metrics').innerHTML=metrics.map(([title,v,u,n,k],i)=>`<button class="tile metric" style="--tone:${colors[i]}"><span>${icon(k)}${title}</span><strong>${v} <small>${u}</small></strong><small>${n}</small><div id="mini${i}"></div></button>`).join('');
 metrics.forEach((_,i)=>{
 const ring=admin&&i===0||i===3;
 const values=i===0&&!admin?Array.from({length:14},(_,n)=>activeDocs.filter(x=>x.mine&&x.state==='POSTED'&&x.day===iso(n-13)).length):i===0?[onHand.size,Math.max(0,d.items.length-onHand.size)]:i===3?[counts[3],counts[2],counts[0]+counts[1]]:Array.from({length:14},(_,n)=>tally(i===1?'IN':'OUT',n-13));
 chart('mini'+i,ring?{color:i===0?[colors[0],'#e6f4f1']:[colors[3],colors[2],'#edf1f6'],series:[{type:'pie',radius:['69%','91%'],label:{show:false},silent:true,data:values}]}:{grid:{left:1,right:1,top:8,bottom:8},xAxis:{type:'category',show:false},yAxis:{show:false},color:[colors[i]],series:[{type:'line',smooth:.35,data:values,showSymbol:false,areaStyle:{opacity:.12}}]});
 $('#mini'+i).parentNode.onclick=()=>{if(!admin&&i===0)navigate('documents?mine=1&status=POSTED&from='+d.today+'&to='+d.today+link);else if(i===0)navigate('inventory?tab=batches'+(scope?'&warehouse='+scope:''));else if(i===3)sheet('效期预警',stockList([...grades[3],...grades[2]]));else navigate('documents?status=POSTED&type='+(i===1?'IN':'OUT')+'&from='+d.today+'&to='+d.today+link)}
 });
 const lowRows=low.map(i=>`<a class="detail" href="${href('IN')}&item=${encodeURIComponent(i.name)}"><span>${h(i.name)}<small>可用 ${fmt(i.qty)} · 安全库存 ${fmt(i.safety)} ${h(i.unit)}</small></span>缺 ${fmt(i.safety-i.qty)} ${h(i.unit)}　入库 ›</a>`);
 const tasks=[['过期待处理',counts[3],'批',3,()=>stockList(grades[3])],['7 天内到期',counts[2],'批',2,()=>stockList(grades[2])],['低库存商品 · 全仓',low.length,'种',1,()=>lowRows.join('')], [admin?'待审核单据':'我提交的待审核单据',pending.length,'张',0,()=>pending.map(docLink).join('')],[admin?'全部草稿':'我的草稿',ordinary.length,'张',1,()=>ordinary.map(docLink).join('')]];
 tasks.push(['驳回待改',rejected.length,'张',3,()=>rejected.map(docLink).join('')],['待盘点 · 全仓',counting.length,'项',0,()=>counting.map(t=>'<a class="detail" href="counts?id='+t.id+'">'+h(t.name)+'</a>').join('')]);
 if(!admin){tasks.unshift(...tasks.splice(3));$('.queue').parentNode.classList.add('keeper')}
 $('#tasks').innerHTML=tasks.map(([n,c,u,i])=>`<button style="--tone:${colors[i]}">${icon(['audit','items','bell','alerts'][i])}<span>${n}</span><strong>${c}</strong>${u}　›</button>`).join('');
 [...$('#tasks').children].forEach((b,i)=>b.onclick=()=>sheet(tasks[i][0],tasks[i][4]()||'暂无待办'));
 $('#low').innerHTML='<small>全部仓库</small>'+low.slice(0,5).map(i=>`<a href="inventory?q=${encodeURIComponent(i.name)}"><span>${h(i.name)}</span><progress max="100" value="${i.pct}"></progress>${Math.floor(i.pct)}%</a>`).join('')+(low.length?'':'暂无低库存商品');
 chart('expiry',{color:colors,title:{text:total+' 批',left:'27%',top:'43%',textAlign:'center'},tooltip:{trigger:'item'},legend:{orient:'vertical',top:'middle',right:0,icon:'circle',itemWidth:9,formatter:n=>n+'  '+counts[names.indexOf(n)]},series:[{type:'pie',center:['28%','50%'],radius:['46%','65%'],label:{show:false},itemStyle:{borderColor:'white',borderWidth:3,borderRadius:5},data:names.map((name,i)=>({name,value:counts[i]}))}]}).on('click',p=>sheet(p.name,stockList(grades[p.dataIndex])));
 const list=stores.filter(w=>!scope||w.id===scope);
 $('#occupation').innerHTML=list.map(w=>`<button><span>${h(w.name)} · ${w.used}/${w.total}</span><b>${w.pct}%</b><progress value="${w.pct}" max="100"></progress></button>`).join('');
 $('#warehouses').innerHTML=list.map((w,i)=>`<button style="--tone:${['#bb8128','#458cdc','#9264d6','#13997c'][stores.indexOf(w)%4]}"><h3>${h(w.name)}</h3>${building(stores.indexOf(w))}<small>${new Set(w.cells.map(l=>l.zone)).size} 个库区 · ${w.total} 个启用库位</small><b>${w.cells.filter(l=>l.grade>=2).length} 个库位需关注　›</b></button>`).join('');
 for(const id of ['#occupation','#warehouses'])[...$(id).children].forEach((b,i)=>b.onclick=()=>openStore(list[i]));
 $('#recent').innerHTML=activeDocs.filter(x=>admin||x.mine).slice(0,5).map(docLink).join('')||'暂无单据';
 lossReport();trend()
}
function building(i){
return `<svg viewBox="0 0 152 112" class="building" aria-hidden="true"><path fill="currentColor" opacity=".12" d="M1 82L72 51l78 29-65 31z"/><path fill="currentColor" d="M22 42l51-23 55 22v39l-50 23-56-23z"/><path fill="#fff" opacity=".48" d="M22 42l56 22v39L22 80z"/><path fill="#fff" opacity=".82" d="M19 40L69 16l31 2 33 22-54 25z"/><path fill="currentColor" opacity=".65" d="M19 40L69 16l31 2-51 24z"/><path fill="#fff" d="M86 94V67l26-12v27z"/><path stroke="currentColor" stroke-width="2" d="M86 73l26-12m-26 18l26-12m-26 18l26-12"/><path fill="#fff" opacity=".82" d="M29 53l41 16v8L29 61z"/><path fill="#25474f" opacity=".4" d="M86 94v-6l26-12v6z"/><path fill="#daa465" d="M9 80l14-7 15 6v15l-14 6-15-6z"/><path fill="#ffe0ad" d="M9 80l14-7 15 6-14 7z"/><path fill="#ad713d" d="M24 86l14-7v15l-14 6z"/><text x="39" y="80" fill="white" font-weight="bold">0${i+1}</text></svg>`}
if(new URLSearchParams(location.search).get('range')==='14')$('#range').value='14';$('#lossRange').onchange=lossReport;$('#wh').onchange=render;render();choose();
}catch(err){console.error(err);root.innerHTML='<section class="tile">工作台数据加载失败。<a href="dashboard">重新加载</a> · <a href="inventory">查看库存</a></section>'}
})();

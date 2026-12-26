(()=>{
const today=document.getElementById('today');
if(today)today.textContent=new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long',day:'numeric',weekday:'long'}).format(new Date());
document.querySelectorAll('form[method=post]').forEach(form=>form.addEventListener('submit',e=>{
 if(e.defaultPrevented)return;
 if(form.dataset.busy)e.preventDefault();else form.dataset.busy='1';
}));
window.addEventListener('pageshow',()=>document.querySelectorAll('form').forEach(f=>delete f.dataset.busy));
if(document.querySelector(".master-dashboard"))return;
window.tables=()=>{
const collator=new Intl.Collator('zh-CN',{numeric:true});
for(const table of document.querySelectorAll('table')){
 if(table.dataset.ready||table.id==='count-grid')continue;table.dataset.ready='1';
 const head=table.tHead?.rows[0],body=table.tBodies[0];
 if(!head||!body)continue;
 const rows=[...body.rows];
 if(!rows.length){body.insertRow().insertCell().colSpan=head.cells.length;body.rows[0].cells[0].textContent='没有符合条件的记录';continue}
 if(rows[0].cells.length!==head.cells.length)continue;
 const bar=document.createElement('div');bar.className='grid-tools';
 bar.innerHTML='<span></span><button type="button">上一页</button><button type="button">下一页</button><button type="button">导出 CSV</button>';
 table.parentElement.before(bar);
 const [info,prev,next,download]=bar.children;
 let page=0,sort=-1,direction=1;
 const render=()=>{
  rows.forEach((r,i)=>r.hidden=Math.floor(i/15)!==page);
  info.textContent='共 '+rows.length+' 条 · 第 '+(page+1)+' / '+Math.ceil(rows.length/15)+' 页';
  prev.disabled=!page;next.disabled=(page+1)*15>=rows.length;
  prev.hidden=next.hidden=rows.length<=15;
 };
 prev.onclick=()=>{page--;render()};next.onclick=()=>{page++;render()};
 const titles=[...head.cells].map(c=>c.textContent.trim());
 const text=(r,i)=>r.cells[i].textContent.trim();
 titles.forEach((title,i)=>{
  if(title==='操作')return;
  const btn=document.createElement('button');btn.type='button';btn.textContent=title+' ↕';
  head.cells[i].replaceChildren(btn);
  btn.onclick=()=>{
   direction=sort===i?-direction:1;sort=i;page=0;
   rows.sort((a,b)=>{
    const x=text(a,i).replace('−','-'),y=text(b,i).replace('−','-');
    return direction*(x&&y&&isFinite(x)&&isFinite(y)?Number(x)-Number(y):collator.compare(x,y));
   });
   [...head.cells].forEach((c,k)=>{if(c.firstChild.tagName==='BUTTON')c.firstChild.textContent=titles[k]+(k===i?(direction>0?' ↑':' ↓'):' ↕')});
   body.replaceChildren(...rows);render();
  };
 });
 download.onclick=()=>{
  const csv=values=>values.filter((_,i)=>titles[i]!=='操作').map(x=>'"'+(/^[=+@-]/.test(x)?"'":"")+x.replaceAll('"','""')+'"').join(',');
  const lines=[csv(titles),...rows.map(r=>csv(titles.map((_,i)=>text(r,i))))];
  const link=document.createElement('a');link.download=document.title.split('|')[0].trim()+'.csv';
  link.href=URL.createObjectURL(new Blob(['\ufeff',lines.join('\r\n')],{type:'text/csv;charset=utf-8'}));link.click();setTimeout(()=>URL.revokeObjectURL(link.href),1000);
 };
 render();
}
};window.tables();
})();
(()=>{
 const side=document.querySelector('.sidebar');if(!side)return;
 const $=s=>document.querySelector(s),header=$('.workspace-header'),nav=side.querySelector('nav');
 const esc=s=>String(s??'').replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
 const base=new URL('.',location.href).pathname;
 const icons={counts:'M8 5H4v16h16V5h-4 M8 3h8v5H8z M8 14l3 3 5-6',
 dashboard:'M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z',
 items:'M3 7l9-5 9 5v10l-9 5-9-5z M3 7l9 5 9-5 M12 12v10 M8 4l9 5',
 documents:'M3 7h17l-4-4 M21 17H4l4 4',inventory:'M3 21V8l9-5 9 5v13z M7 21V11h10v10 M7 15h10 M7 18h10',
 alerts:'M12 3L2 21h20z M12 10v4 M12 17v.2',analytics:'M4 4v16h17 M8 15v-3 M13 15V6 M18 15V9',
 users:'M16 21v-2a5 5 0 0 0-5-5H7a5 5 0 0 0-5 5v2 M9 10a4 4 0 1 1 0-8 4 4 0 0 1 0 8 M16 3q7 4 0 7 M18 14q5 1 4 7',
 audit:'M3 11a9 9 0 1 1 2 7 M3 4v7h6 M12 7v6l4 2',
 search:'M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0 M15 15l6 6',menu:'M3 5h18 M3 12h18 M3 19h18',bell:'M5 16l1-3V9a6 6 0 0 1 12 0v4l2 4H4z M10 20q2 3 4 0',
 full:'M3 9V3h6 M15 3h6v6 M21 15v6h-6 M9 21H3v-6',refresh:'M21 11A9 9 0 1 0 19 18 M21 4v7h-7',
 settings:'M3 6h18 M3 17h18 M8 3v6 M16 14v6',
 arrow:'M4 12h16 M14 6l6 6-6 6',down:'M12 3v14 M7 12l5 5 5-5 M3 17v4h18v-4',up:'M12 17V3 M7 8l5-5 5 5 M3 17v4h18v-4'};
 const icon=k=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${icons[k]||icons.audit}"/></svg>`;
 const admin=side.dataset.admin==='true',user=header.querySelector('.account span').textContent;
 const mode=new URLSearchParams(location.search).get('view');
 const links=window.stockPreview?.links||[['dashboard','工作台'],['items','基础资料管理'],['documents','出入库管理'],['counts','盘点任务'],['inventory','库存查询'],['alerts','预警统计'],['analytics','数据分析','dashboard?view=analysis'],...(admin?[['users','用户管理'],['audit','操作记录']]:[]),['settings','修改密码','password']];
 nav.innerHTML=links.map(([k,n,path],i)=>{
 const active=window.stockPreview?k==='dashboard':k==='analytics'?mode==='analysis':k==='items'?/\/(items|warehouses|zones|locations|batches)$/.test(location.pathname):location.pathname.endsWith('/'+(path||k))&&mode!=='analysis';
 return (i===0||i===7?`<small>${i?'系统管理':'工作空间'}</small>`:'')+`<div class="nrow"><a title="${n}" class="nav-item ${active?'active':''}" href="${base}${path||k}">${icon(k)}<span>${n}</span>${k==='alerts'?'<b id="alertCount"></b>':''}</a>${i===1?'<button title="展开基础资料" id="expandNav">⌄</button>':''}</div>`+(i===1?`<div class="sub" hidden>${['items','warehouses','zones','locations','batches'].map((p,i)=>`<a href="${base}${p}">${['商品','仓库','库区','库位','批次'][i]}</a>`).join('')}</div>`:'')
 }).join('');
 $('#expandNav').onclick=()=>$('.sub').hidden=!$('.sub').hidden;
 const initials=esc(user.slice(0,1).toUpperCase());
 side.insertAdjacentHTML('beforeend',`<a href="password" class="profile"><b>${initials}</b><span>${esc(user)}<small>${window.stockPreview?'只读访客':admin?'系统管理员':'库管员'}</small></span></a>`);
 header.insertAdjacentHTML('afterbegin',`<button id="fold" title="切换导航">${icon('menu')}</button><div class="finder">${icon('search')}<input type="search" aria-label="全局搜索" placeholder="搜索商品、批次、单据、库位"><kbd>Ctrl K</kbd></div><div class="tools">${[['refresh','刷新数据'],['full','切换全屏'],['bell','消息通知']].map(([id,t])=>`<button id="${id}" title="${t}">${icon(id)}</button>`).join('')}</div>`);
 header.querySelector('.account span').prepend(Object.assign(document.createElement('b'),{textContent:user.slice(0,1).toUpperCase()}));
 if(mode==='analysis')$('.breadcrumb').textContent='数据分析';
 const fold=()=>document.body.classList.toggle('folded');
 window.matchMedia('(max-width:800px)').addEventListener('change',e=>document.body.classList.toggle('folded',!e.matches&&localStorage.fxFold==='1'));
 if(localStorage.fxFold==='1'&&innerWidth>800)fold();
 $('#fold').onclick=()=>{fold();if(innerWidth>800)localStorage.fxFold=document.body.classList.contains('folded')?'1':'0'};
 $('#full').onclick=()=>document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen();
 $('#refresh').onclick=()=>location.assign(location.href);
 const pop=document.createElement('section');pop.className='search-pop';pop.hidden=true;header.append(pop);
 const search=$('.finder input');
 document.addEventListener('keydown',e=>{if(e.ctrlKey&&e.key.toLowerCase()==='k'){e.preventDefault();search.focus()}if(e.key==='Escape')pop.hidden=true});
 document.addEventListener('click',e=>{if(!header.contains(e.target))pop.hidden=true});
 const data=window.stockPreview?Promise.resolve(window.stockPreview.data):fetch(base+'overview-data').then(r=>{if(!r.ok)throw Error();return r.json()}).then(d=>Object.assign({tasks:[],docs:[],docScope:[],flow:[],stock:[],items:[],batches:[],places:[],stores:[]},d));
 window.fx={data,esc,icon,admin,user,mode};
 data.then(d=>{
 const url=encodeURIComponent,results=[],units=new Map(d.items.map(i=>[i.id,i])),sums={},used=new Set();
 for(const i of d.items)results.push(['商品',i.name,'inventory?q='+url(i.name)]);
 for(const b of d.batches)results.push(['批次',units.get(b.sku).name+' / '+b.code,'batches?q='+url(b.code)]);
 for(const x of d.docs)results.push(['单据',x.code,'documents?id='+x.id]);
 for(const l of d.places)results.push(['库位',l.zone+' / '+l.code,'inventory?tab=batches&location='+l.id]);
 const batches=new Map(d.batches.map(b=>[b.id,b]));
 for(const s of d.stock){const b=batches.get(s.batch);used.add(b.id);if(b.days>=0)sums[b.sku]=(sums[b.sku]||0)+s.qty}
 const count=d.items.filter(i=>i.enabled&&(sums[i.id]||0)<i.safety).length;
 const notices=[['已过期库位记录',d.stock.filter(s=>batches.get(s.batch).days<0).length,'alerts?focus=expired'],['7天内到期库位记录',d.stock.filter(s=>batches.get(s.batch).days>=0&&batches.get(s.batch).days<=7).length,'alerts?focus=soon'],['低库存商品',count,'alerts?focus=low'],[admin?'待审核':'我的驳回单',d.docs.filter(x=>admin?x.state==='PENDING':x.mine&&x.state==='REJECTED').length,admin?'documents?status=PENDING':'documents?status=REJECTED&mine=1']];
 const total=notices.slice(0,3).reduce((v,x)=>v+x[1],0);
 $('#alertCount').textContent=total||'';$('#bell').classList.toggle('dot',!!total);
 const show=rows=>{pop.hidden=false;pop.innerHTML=rows.map(([n,t,p])=>`<a href="${base}${esc(p)}"><small>${n}</small>${esc(t)}</a>`).join('')||'<p>没有匹配记录</p>'};
 $('#bell').onclick=()=>show(notices);
 search.oninput=search.onfocus=()=>{const q=search.value.trim().toLowerCase();if(!q){pop.hidden=true;return}const counts={};show(results.filter(([k,t])=>t.toLowerCase().includes(q)&&(counts[k]=(counts[k]||0)+1)<=4))};
 search.onkeydown=e=>{if(!pop.hidden&&e.key==='Enter')pop.querySelector('a')?.click()};
 if(search.value)search.oninput();
 }).catch(()=>{$('#bell').onclick=()=>location.assign('alerts');search.placeholder='搜索服务暂不可用，请刷新'});
})();

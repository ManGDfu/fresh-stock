(()=>{
const $=s=>document.querySelector(s);
document.addEventListener('submit',e=>{
 const f=e.target;
 if(f.dataset.confirm&&!confirm((e.submitter?.textContent||'')+'　'+f.dataset.confirm)){
    e.preventDefault();delete f.dataset.busy;
 }
},true);
const scope=$('#scope');
if(scope)window.fx.data.then(d=>{
 const [w,z,i]=scope.querySelectorAll('select');
 const all=(s,name,rows)=>s.replaceChildren(new Option(name,'0'),...rows.map(x=>new Option(x.name,x.id)));
 all(w,'全部仓库',d.stores);all(i,'全部商品',d.items);
 w.onchange=()=>all(z,'全部库区',[...new Map(d.places.filter(l=>!+w.value||l.wh===+w.value).map(l=>[l.zoneId,{name:l.zone,id:l.zoneId}])).values()]);
 w.onchange();scope.querySelector('button').disabled=false
}).catch(()=>scope.textContent='仓库数据加载失败，请刷新。');
for(const el of document.querySelectorAll('#count-grid input')){
 el.oninput=()=>{const cells=el.closest('tr').cells;cells[5].textContent=el.value===''?'—':(+el.value-Number(cells[3].textContent)).toFixed(3)}
}
const ct=$('#count-grid');
if(ct){
 const btn=document.createElement('button');btn.type='button';btn.textContent='导出盘点结果';
 btn.onclick=()=>{
 const csv=[...ct.rows].map(row=>[...row.cells].map(td=>'"'+(td.querySelector('input')?.value??td.textContent).replace(/^[=+@-]/,"'$&").replaceAll('"','""')+'"').join(',')).join('\r\n');
 let a=document.createElement('a');a.href=URL.createObjectURL(new Blob(['\ufeff',csv]));a.download='盘点结果.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),2000)
 };
 $('.linebar').append(btn)
}
const panel=$('.items-form-panel');
if(panel){
 const dlg=document.createElement('dialog');dlg.className='drawer';document.body.append(dlg);
 const btn=document.createElement('button');btn.className='solid';btn.textContent='＋ 新增资料';$('.items-heading').append(btn);
 dlg.append(panel);btn.onclick=()=>dlg.showModal();
 const close=document.createElement('button');close.textContent='关闭';close.className='exit-drawer';close.onclick=()=>dlg.close();panel.prepend(close);
 if($('.items-notice.error')||panel.querySelector('[name=id]')?.value){if($('.items-notice.error'))panel.prepend($('.items-notice.error'));dlg.showModal()}
}
})();
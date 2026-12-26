(async()=>{try{
const f=document.querySelector('#document-form'),type=f.elements.type,box=f.querySelector('#doc-lines');
const {data,esc}=window.fx,d=await data,stock=new Map(d.stock.map(s=>[s.batch+'-'+s.loc,s.qty]));
const items=new Map(d.items.map(x=>[x.id,x])),whs=new Map(d.stores.map(x=>[x.id,x.name]));
const template=document.querySelector('#line-template').content,el=id=>document.getElementById(id);
const opt=(id,n)=>'<option value="'+id+'">'+esc(n)+'</option>';
const valid=d.batches.filter(b=>items.get(b.sku).enabled),places=d.places.filter(l=>l.enabled);
template.querySelector('[name=batchId]').innerHTML=opt('','请选择')+valid.map(b=>{
 const i=items.get(b.sku);
 return '<option data-unit="'+esc(i.unit)+'" data-temp="'+i.temp+'" data-expired="'+(b.days<0||b.made>d.today)+'" value="'+b.id+'">'+esc(i.name+' / '+b.code+' / '+b.expiry)+'</option>'
}).join('');
for(let field of ['locationId','target'])template.querySelector('[name='+field+']').innerHTML=opt('','请选择')+places.map(l=>'<option data-temp="'+l.temp+'" data-wh="'+l.wh+'" value="'+l.id+'">'+esc(whs.get(l.wh)+' / '+l.zone+' / '+l.code)+'</option>').join('');
if([...type.options].some(o=>o.value===type.dataset.value))type.value=type.dataset.value;
el('product').innerHTML=d.items.filter(i=>i.enabled).map(i=>opt(i.id,i.name+' · '+i.unit)).join('');
el('store').innerHTML=opt('','全部仓库')+d.stores.map(w=>opt(w.id,w.name)).join('');
el('allocate').onclick=()=>{
 const need=Number(el('need').value),store=+el('store').value,msg=el('fefo').querySelector('span');
 let left=Math.round(need*1000);const plan=[];
 if(!(left>0)||Math.abs(need*1000-left)>1e-6){msg.textContent='请填写正数，最多三位小数';return}
 for(const b of valid.filter(b=>b.sku===+el('product').value&&b.days>=0&&b.made<=d.today).sort((a,b)=>a.days-b.days||a.id-b.id)){
  for(const l of places.filter(l=>!store||l.wh===store)){
   const qty=Math.min(left,Math.round((stock.get(b.id+'-'+l.id)||0)*1000));
   if(qty){plan.push([b.id,l.id,qty/1000,'']);left-=qty}
  }
 }
 if(left||plan.length>30){msg.textContent=left?'可用库存不足，缺 '+left/1000:'超过30行，请分单';return}
 if([...box.querySelectorAll('[name=batchId]')].some(b=>b.value)&&!confirm('替换当前明细？'))return;
 box.replaceChildren();plan.forEach(add);msg.textContent='已分配 '+plan.length+' 行，请核对后保存';
};
function add(values=[]){
 const row=document.querySelector('#line-template').content.firstElementChild.cloneNode(true);
 box.append(row);
 const [q,b,w,l,t,n]=row.querySelectorAll('input,select');
 const wh=new Map([...l.options].slice(1).map(o=>[o.dataset.wh,o.text.split(' / ')[0]]));
 wh.forEach((name,id)=>w.add(new Option(name,id)));
 if(values.length){b.value=values[0];l.value=values[1];n.value=values[2];t.value=values[3];}
 const amount=(id,loc)=>stock.get(id+'-'+loc)||0;
 function refresh(){
  const mode=type.value,move=mode==='MOVE',count=mode==='COUNT',out=['MOVE','OUT','LOSS'].includes(mode);
  const allowed=(o,batch)=>!o.value||!batch?.value||batch.dataset.temp==='ANY'||batch.dataset.temp===o.dataset.temp;
  for(const o of [...b.options].slice(1)){
   o.hidden=!o.text.includes(q.value.trim())||(['IN','RETURN','OUT','MOVE'].includes(mode)&&o.dataset.expired==='true')||
   (out&&![...l.options].some(p=>(!w.value||p.dataset.wh===w.value)&&amount(o.value,p.value)>0));
  }
  if(b.selectedOptions[0]?.hidden)b.value='';
  const batch=b.selectedOptions[0];
  for(const o of [...l.options].slice(1))o.hidden=!!((w.value&&w.value!==o.dataset.wh)||(out&&b.value&&!amount(b.value,o.value))||(['IN','RETURN'].includes(mode)&&!allowed(o,batch)));
  if(l.selectedOptions[0]?.hidden)l.value='';
  for(const o of [...t.options].slice(1))o.hidden=o.value===l.value||!allowed(o,batch);
  if(t.selectedOptions[0]?.hidden)t.value='';
  t.parentElement.hidden=!move;t.required=move;
  n.min=count?'0':'0.001';n.removeAttribute('max');
  const qty=amount(b.value,l.value),unit=batch?.dataset.unit||'';
  if(out&&b.value&&l.value)n.max=qty;
  row.querySelector('span').textContent=(count?'实盘数量':'数量')+' '+unit;
  row.querySelector('small').textContent=b.value&&l.value?'账面 '+qty+' '+unit+(count&&n.value?' · 差异 '+(+n.value-qty).toFixed(3):''):'';
 }
 row.refresh=refresh;row.oninput=refresh;row.onchange=refresh;
 row.querySelector('button').onclick=()=>{if(box.querySelectorAll('.doc-line').length>1)row.remove()};
 refresh();
}
const reasons=document.createElement('datalist');
reasons.id='loss-reasons';
for(const text of ['包装破损','到期报废','搬运损坏','储存异常','质量异常'])reasons.append(new Option(text,text));
f.append(reasons);
function update(){
 if(type.value==='LOSS')f.elements.remark.setAttribute('list',reasons.id);
 else f.elements.remark.removeAttribute('list');
 const v=type.value;el('fefo').hidden=v!=='OUT';
 f.elements.remark.required=['COUNT','RETURN','LOSS'].includes(v);
 document.querySelector('#guide').textContent=({OUT:'按商品筛选后，优先选择最早到期的有效批次。',MOVE:'选择有库存的来源和不同的调入库位。',COUNT:'填写实盘数量，仅提交差异行。请填写盘点原因。',RETURN:'仅接收已验收合格的退货，请记录原单号和原因。',LOSS:'请填写损耗原因。',IN:'按商品储存温区筛选库位。'})[v];
 box.querySelectorAll('.doc-line').forEach(r=>r.refresh());
}
type.onchange=update;
const rows=box.querySelectorAll('[data-line]');
if(rows.length)rows.forEach(r=>add(r.dataset.line.split(',')));else {
 const p=new URLSearchParams(location.search);
 add(p.has('batch')?[p.get('batch'),p.get('loc')||'', '', '']:[]);
 if(p.has('item')){const input=box.querySelector('input[type=search]');input.value=p.get('item');input.closest('.doc-line').refresh()}
}
document.querySelector('#add-line').onclick=()=>box.querySelectorAll('.doc-line').length<30?add():alert('每张单据最多30行');
update();f.querySelector('.solid').disabled=false;
}catch(e){console.error(e);document.getElementById('guide').textContent='批次读取失败，请重新打开页面。'}})();
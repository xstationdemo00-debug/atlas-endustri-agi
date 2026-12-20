const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const fail=()=>{throw new Error('Özel ihale taslağı yanıtı doğrulanamadı.');};
const exact=(v,keys)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===keys.length&&keys.every(k=>Object.hasOwn(v,k));
const summaryKeys=['id','title','created_at','state','item_count'];
function summary(v){
 if(!uuid.test(typeof v.id==='string'?v.id:'')||typeof v.title!=='string'||!v.title.trim()||v.title.length>180||typeof v.created_at!=='string'||!Number.isFinite(Date.parse(v.created_at))||v.state!=='draft'||!Number.isInteger(v.item_count)||v.item_count<1||v.item_count>200)fail();
 return Object.fromEntries(summaryKeys.map(k=>[k,v[k]]));
}
export function normalizeDraftList(v){
 if(!exact(v,['ok','items'])||v.ok!==true||!Array.isArray(v.items)||v.items.length>50)fail();
 const seen=new Set();
 return v.items.map(x=>{if(!exact(x,summaryKeys))fail();const row=summary(x);if(seen.has(row.id))fail();seen.add(row.id);return row;});
}
export function normalizeDraftDetail(v,id){
 if(!exact(v,['ok',...summaryKeys,'items'])||v.ok!==true||v.id!==id)fail();
 const row=summary(v);
 if(!Array.isArray(v.items)||v.items.length!==row.item_count)fail();
 const seen=new Set();
 const items=v.items.map((x,i)=>{
  if(!exact(x,['position_no','code','description','unit','quantity','review_status'])||x.position_no!==i+1||typeof x.code!=='string'||!/^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$/.test(x.code)||typeof x.description!=='string'||!x.description.trim()||x.description.length>1000||typeof x.unit!=='string'||!x.unit.trim()||x.unit.length>12||typeof x.quantity!=='number'||!Number.isFinite(x.quantity)||x.quantity<=0||x.quantity>=1e9||x.review_status!=='pending')fail();
  const key=x.code.toUpperCase();if(seen.has(key))fail();seen.add(key);return {...x};
 });
 return {...row,items};
}
export function draftDetailArgs(id){if(typeof id!=='string'||!uuid.test(id))fail();return {p_id:id};}

export function draftCreateArgs(requestId,title,rows){
 const bad=()=>{throw new Error('Özel taslak girdisi geçersiz.');};
 if(typeof requestId!=='string'||!uuid.test(requestId)||typeof title!=='string'||/[\x00-\x1f\x7f-\x9f]/.test(title)||!title.trim()||title.trim().length>180||!Array.isArray(rows)||rows.length<1||rows.length>200)bad();
 const seen=new Set();
 const items=rows.map((x,i)=>{
  if(!exact(x,['position_no','code','description','unit','quantity','review_status'])||x.position_no!==i+1||x.review_status!=='pending'||typeof x.code!=='string'||!/^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$/.test(x.code)||typeof x.description!=='string'||!x.description.trim()||x.description.length>1000||/[\x00-\x08\x0b-\x1f\x7f-\x9f]/.test(x.description)||typeof x.unit!=='string'||!x.unit.trim()||x.unit.length>12||/[\x00-\x1f\x7f-\x9f]/.test(x.unit)||typeof x.quantity!=='number'||!Number.isFinite(x.quantity)||x.quantity<=0||x.quantity>=1e9||Number(x.quantity.toFixed(6))!==x.quantity)bad();
  const key=x.code.toUpperCase();if(seen.has(key))bad();seen.add(key);
  return {code:x.code,description:x.description.trim(),unit:x.unit.trim(),quantity:x.quantity};
 });
 return {p_request_id:requestId,p_title:title.trim(),p_items:items};
}
export function normalizeDraftReceipt(v,count){
 if(!exact(v,['ok','id','state','item_count','changed'])||v.ok!==true||typeof v.id!=='string'||!uuid.test(v.id)||v.state!=='draft'||!Number.isInteger(count)||count<1||count>200||v.item_count!==count||typeof v.changed!=='boolean')throw new Error('Özel taslak makbuzu doğrulanamadı.');
 return {id:v.id,state:v.state,item_count:v.item_count,changed:v.changed};
}
export function normalizeDraftDeletion(v,id){
 if(typeof id!=='string'||!uuid.test(id)||!exact(v,['ok','draft_id','state','removed_sources','removed_technical','changed'])||v.ok!==true||v.draft_id!==id||v.state!=='deleted'||!Number.isInteger(v.removed_sources)||v.removed_sources<0||v.removed_sources>2||typeof v.removed_technical!=='boolean'||typeof v.changed!=='boolean')throw new Error('Silme makbuzu doğrulanamadı.');
 return {draft_id:id,state:v.state,removed_sources:v.removed_sources,removed_technical:v.removed_technical,changed:v.changed};
}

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

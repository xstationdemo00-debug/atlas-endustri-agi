const exact=(v,ks)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===ks.length&&ks.every(k=>Object.hasOwn(v,k));
const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const clean=(s,min,max)=>typeof s==='string'&&s===s.trim()&&[...s].length>=min&&[...s].length<=max&&!/[\x00-\x1f\x7f-\x9f]/.test(s);
function validDate(s){if(s===null)return true;if(typeof s!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(s)||s<'1900-01-01'||s>'2100-12-31')return false;const d=new Date(s+'T00:00:00Z');return Number.isFinite(d.getTime())&&d.toISOString().slice(0,10)===s;}
export function noteArgs(requestId,form){
 if(!uuid(requestId)||!exact(form,['type','name','issuer','valid_until'])||!['mesleki','isg'].includes(form.type)||typeof form.name!=='string'||typeof form.issuer!=='string'||!clean(form.name.trim(),1,120)||!clean(form.issuer.trim(),0,120)||!validDate(form.valid_until===''?null:form.valid_until))throw new Error('Geçersiz belge notu.');
 return {p_request_id:requestId,p_type:form.type,p_name:form.name.trim(),p_issuer:form.issuer.trim(),p_valid_until:form.valid_until||null};
}
export function noteList(v){
 if(!exact(v,['ok','items'])||v.ok!==true||!Array.isArray(v.items)||v.items.length>50)throw new Error('Belge notları doğrulanamadı.');
 const seen=new Set();
 return v.items.map(x=>{if(!exact(x,['id','type','name','issuer','valid_until','status'])||!uuid(x.id)||seen.has(x.id)||!['mesleki','isg'].includes(x.type)||!clean(x.name,1,120)||!clean(x.issuer,0,120)||!validDate(x.valid_until)||x.status!=='pending')throw new Error('Belge notu doğrulanamadı.');seen.add(x.id);return {...x};});
}
export function noteReceipt(v){
 if(!exact(v,['ok','id','status','changed'])||v.ok!==true||!uuid(v.id)||v.status!=='pending'||typeof v.changed!=='boolean')throw new Error('Belge notu makbuzu doğrulanamadı.');
 return {id:v.id,status:v.status,changed:v.changed};
}
export function noteDeleteReceipt(v,id){if(!uuid(id)||!exact(v,['ok','id','state','changed'])||v.ok!==true||v.id!==id||v.state!=='deleted'||typeof v.changed!=='boolean')throw Error('Silme makbuzu doğrulanamadı.');return {id,state:v.state,changed:v.changed};}

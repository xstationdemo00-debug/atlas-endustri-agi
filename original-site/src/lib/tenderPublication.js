const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const exact=(v,ks)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===ks.length&&ks.every(k=>Object.hasOwn(v,k));
const fields={"title":230,"public_summary":600,"official_source_url":2000,"deadline":10,"deadline_time":5,"city":80,"industry":130};
export function publicationList(v){if(!exact(v,['ok','items'])||v.ok!==true||!Array.isArray(v.items)||v.items.length>300)throw Error('İlan listesi doğrulanamadı.');const seen=new Set();return v.items.map(x=>{if(!exact(x,['id','updated_at',...Object.keys(fields),'notice_reference','source_platform','public_visible','is_demo'])||!uuid(x.id)||seen.has(x.id)||typeof x.updated_at!=='string'||!Number.isFinite(Date.parse(x.updated_at))||x.is_demo!==false||typeof x.public_visible!=='boolean'||Object.entries({...fields,notice_reference:55,source_platform:90}).some(([k,max])=>typeof x[k]!=='string'||[...x[k]].length>max))throw Error('İlan kaydı doğrulanamadı.');seen.add(x.id);return {...x};});}
export function publicationArgs(id,stamp,action,patch,confirm){if(!uuid(id)||typeof stamp!=='string'||!Number.isFinite(Date.parse(stamp))||!['draft','publish','withdraw'].includes(action)||confirm!==true||!exact(patch,action==='withdraw'?[]:Object.keys(fields)))throw Error('Geçersiz yayın işlemi.');if(action!=='withdraw'&&Object.entries(fields).some(([k,max])=>typeof patch[k]!=='string'||[...patch[k]].length>max||/[\x00-\x1f\x7f-\x9f]/.test(patch[k])))throw Error('Geçersiz ilan alanı.');return {p_id:id,p_expected_updated_at:stamp,p_action:action,p_patch:patch,p_confirm:true};}
export function publicationReceipt(v,id,action){if(!exact(v,['ok','id','state','updated_at','public_visible'])||v.ok!==true||!uuid(id)||v.id!==id||!['draft','publish','withdraw'].includes(action)||v.state!==({draft:'draft',publish:'published',withdraw:'withdrawn'}[action])||v.public_visible!==(action==='publish')||typeof v.updated_at!=='string'||!Number.isFinite(Date.parse(v.updated_at)))throw Error('Yayın makbuzu doğrulanamadı.');return {...v};}

// Tender input uses Turkish civil time, regardless of the browser's time zone.
export function deadlineOpen(day, time, now = Date.now()) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(time)) return false;
  const stamp = Date.parse(day + 'T' + time + ':00+03:00');
  return stamp > now && new Date(stamp + 10800000).toISOString().slice(0,10) === day;
}

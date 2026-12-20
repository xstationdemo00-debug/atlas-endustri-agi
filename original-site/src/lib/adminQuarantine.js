export function normalizeAdminQuarantine(data){
 const fail=()=>{throw new Error('Karantina kuyruğu yanıtı doğrulanamadı.');};
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger'];
 if(data?.ok!==true||!Array.isArray(data.items)||data.items.length>50)fail();
 const ids=new Set();
 return data.items.map(x=>{
  if(!x||(x.scan_state!==undefined&&!['pending','error','clear','blocked'].includes(x.scan_state))||typeof x.upload_id!=='string'||!uuid.test(x.upload_id)||ids.has(x.upload_id)
   ||typeof x.company_id!=='string'||!uuid.test(x.company_id)
   ||!(x.company_name===null||typeof x.company_name==='string')||!types.includes(x.type)
   ||!['pdf','png','jpeg','webp'].includes(x.format)||x.state!=='quarantined'
   ||!Number.isInteger(x.size_bytes)||x.size_bytes<1||x.size_bytes>10485760
   ||typeof x.uploaded_at!=='string'||!Number.isFinite(Date.parse(x.uploaded_at)))fail();
  ids.add(x.upload_id);
  return {...(x.scan_state===undefined?{}:{scan_state:x.scan_state}),upload_id:x.upload_id,company_id:x.company_id,company_name:(x.company_name||'').slice(0,160),type:x.type,format:x.format,size_bytes:x.size_bytes,uploaded_at:x.uploaded_at,state:x.state};
 });
}

export async function loadAdminQuarantine(invoke){
 const response=await invoke('adminCompanyDocumentQuarantine',{});
 return normalizeAdminQuarantine(response?.data);
}

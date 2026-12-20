export function normalizeOwnerQuarantine(data,companyId){
 const fail=()=>{throw new Error('Özel belge durumu doğrulanamadı.');};
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger'];
 if(typeof companyId!=='string'||!uuid.test(companyId)||data?.ok!==true||data.company_id!==companyId||!Array.isArray(data.items)||data.items.length>7)fail();
 const ids=new Set(),seenTypes=new Set();
 return data.items.map(x=>{
  if(!x||(x.scan_state!==undefined&&!['pending','error','clear','blocked'].includes(x.scan_state))||typeof x.upload_id!=='string'||!uuid.test(x.upload_id)||ids.has(x.upload_id)
   ||!types.includes(x.type)||seenTypes.has(x.type)||!['pdf','png','jpeg','webp'].includes(x.format)
   ||x.state!=='quarantined'||!Number.isInteger(x.size_bytes)||x.size_bytes<1||x.size_bytes>10485760
   ||typeof x.uploaded_at!=='string'||!Number.isFinite(Date.parse(x.uploaded_at)))fail();
  ids.add(x.upload_id);seenTypes.add(x.type);
  return {...(x.scan_state===undefined?{}:{scan_state:x.scan_state}),upload_id:x.upload_id,type:x.type,format:x.format,size_bytes:x.size_bytes,uploaded_at:x.uploaded_at,state:x.state};
 });
}

export async function loadOwnerQuarantine(invoke,companyId){
 const result=await invoke('myCompanyDocumentQuarantine',{company_id:companyId});
 return normalizeOwnerQuarantine(result?.data,companyId);
}

export async function withdrawOwnerQuarantine(invoke,companyId,uploadId){
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 if(typeof companyId!=='string'||!uuid.test(companyId)||typeof uploadId!=='string'||!uuid.test(uploadId))throw new Error('Geçersiz belge kimliği.');
 const result=await invoke('withdrawCompanyDocumentQuarantine',{company_id:companyId,upload_id:uploadId});
 const data=result?.data;
 if(data?.ok!==true||data.upload_id!==uploadId||data.state!=='withdrawn'||typeof data.changed!=='boolean')throw new Error('Geri çekme doğrulanamadı.');
 return {upload_id:uploadId,state:'withdrawn',changed:data.changed};
}

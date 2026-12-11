export function normalizeVerificationQueue(data) {
  const fail=()=>{throw new Error('Firma doğrulama kuyruğu yanıtı doğrulanamadı.');};
  const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri'];
  if(data?.ok!==true||!Array.isArray(data.items)||data.items.length>50)fail();
  const ids=new Set();
  return data.items.map(item=>{
    if(!item||typeof item.id!=='string'||!uuid.test(item.id)||ids.has(item.id)
      ||typeof item.company_id!=='string'||!uuid.test(item.company_id)
      ||typeof item.submitted_at!=='string'||!Number.isFinite(Date.parse(item.submitted_at))
      ||!Array.isArray(item.evidence)||item.evidence.length>3
      ||!(item.company_name===null||typeof item.company_name==='string')
      ||!(item.city===null||typeof item.city==='string'))fail();
    ids.add(item.id);
    const documents=new Map();
    for(const entry of item.evidence){
      if(!entry||!types.includes(entry.type)||documents.has(entry.type)
        ||!['ready','rejected','withdrawn'].includes(entry.state))fail();
      documents.set(entry.type,entry.state);
    }
    return {id:item.id,company_id:item.company_id,company_name:(item.company_name||'').slice(0,160),
      city:(item.city||'').slice(0,90),submitted_at:item.submitted_at,
      evidence:types.map(type=>({type,state:documents.get(type)||'missing'}))};
  });
}

export async function loadVerificationQueue(invoke) {
  const result=await invoke('adminCompanyVerificationQueue',{});
  return normalizeVerificationQueue(result?.data);
}

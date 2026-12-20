export function normalizeIntake(data,companyId){
 const fail=()=>{throw Error('Başvuru durumu doğrulanamadı.');};
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri'];
 if(typeof companyId!=='string'||!uuid.test(companyId)||data?.ok!==true||data.company_id!==companyId||!Array.isArray(data.evidence))fail();
 if(data.intake_status==='no_open_intake'){
  if(data.receipt_id!==null||data.submitted_at!==null||data.evidence.length!==0)fail();
  const result={intake_status:'no_open_intake',receipt_id:null,submitted_at:null,evidence:[]};
  if(Object.hasOwn(data,'correction_documents')){
   const corrections=data.correction_documents;
   if(!Array.isArray(corrections)||!corrections.length||corrections.length>3||
      new Set(corrections).size!==corrections.length||corrections.some(t=>!types.includes(t)))fail();
   result.correction_documents=[...corrections];
  }
  return result;
 }
 if(data.intake_status!=='submitted'||typeof data.receipt_id!=='string'||!uuid.test(data.receipt_id)||typeof data.submitted_at!=='string'||!Number.isFinite(Date.parse(data.submitted_at))||data.evidence.length!==3)fail();
 const map=new Map();
 for(const x of data.evidence){
  if(!x||!types.includes(x.type)||map.has(x.type)||!['ready','rejected','withdrawn','missing'].includes(x.state))fail();
  map.set(x.type,x.state);
 }
 return {intake_status:'submitted',receipt_id:data.receipt_id,submitted_at:data.submitted_at,evidence:types.map(type=>({type,state:map.get(type)}))};
}

export function verificationProfileComplete(company){
 return Boolean(company&&['name','legal_name','tax_number','city','phone','email'].every(k=>typeof company[k]==='string'&&company[k].trim())&&Array.isArray(company.capability_tags)&&company.capability_tags.some(x=>typeof x==='string'&&x.trim()));
}

export async function loadCompanyIntake(invoke,companyId){
 const response=await invoke('myCompanyVerificationStatus',{company_id:companyId});
 return normalizeIntake(response?.data,companyId);
}

export async function submitCompanyIntake(invoke,companyId){
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 if(typeof companyId!=='string'||!uuid.test(companyId))throw Error('Geçersiz firma kimliği.');
 const result=(await invoke('submitCompanyVerification',{company_id:companyId}))?.data;
 if(result?.ok===false){
  const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri'];
  if(result.missing_documents!==undefined&&(!Array.isArray(result.missing_documents)||!result.missing_documents.length||result.missing_documents.length>3||new Set(result.missing_documents).size!==result.missing_documents.length||!result.missing_documents.every(x=>types.includes(x))))throw Error('Geçersiz başvuru yanıtı.');
  return {ok:false,missing_documents:result.missing_documents||[]};
 }
 if(result?.ok!==true||typeof result.id!=='string'||!uuid.test(result.id)||result.status!=='in_review'||typeof result.changed!=='boolean')throw Error('Başvuru makbuzu doğrulanamadı.');
 return {ok:true,id:result.id,status:'in_review',changed:result.changed};
}

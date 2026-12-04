import { useEffect, useState } from 'react';
import { base44 } from '@/api/base44Client';

const SECTORS={
 piping:'Boru tesisatı',welding:'Kaynak',machining:'Talaşlı imalat',
 mechanical_installation:'Mekanik montaj',industrial_maintenance:'Endüstriyel bakım',
 coating:'Kaplama',structural_steel:'Çelik konstrüksiyon',industrial_equipment:'Endüstriyel ekipman',
 material_supply:'Malzeme tedariki',construction:'İnşaat'
};

function PreferenceForm({ company,onSaved }){
 const [optIn,setOptIn]=useState(company.opt_in===true);
 const [sectors,setSectors]=useState(Array.isArray(company.sectors)?company.sectors:[]);
 const [busy,setBusy]=useState(false),[error,setError]=useState(''),[notice,setNotice]=useState('');
 const options=[...new Set([...Object.keys(SECTORS),...sectors])];
 async function save(event){
  event.preventDefault();
  if(busy)return;
  setBusy(true);setError('');setNotice('');
  try{
   const response=await base44.functions.invoke('myTenderPreferences',{
    p_company_id:company.id,p_opt_in:optIn,p_sectors:sectors
   });
   const result=response?.data;
   if(result?.ok!==true||result.id!==company.id||result.opt_in!==optIn)throw new Error('Tercih güncellemesi doğrulanamadı.');
   setSectors(result.sectors);setNotice('Bildirim tercihleriniz kaydedildi.');
   await onSaved();
  }catch(err){setError(err?.message||'Tercihler kaydedilemedi.');}
  finally{setBusy(false);}
 }
 return <form onSubmit={save} className="space-y-3 rounded-lg border border-border p-4">
  <h3 className="font-semibold">{company.name||'Firma'}</h3>
  <label className="flex items-start gap-2 text-sm">
   <input type="checkbox" checked={optIn} disabled={busy} onChange={e=>setOptIn(e.target.checked)}/>
   Uygun ihale araştırmaları için uygulama içi bildirim almak istiyorum.
  </label>
  <fieldset disabled={busy} className="grid gap-2 sm:grid-cols-2">
   <legend className="mb-2 text-xs font-semibold">İlgilendiğim sektörler</legend>
   {options.map(tag=><label key={tag} className="flex items-center gap-2 text-xs">
    <input type="checkbox" checked={sectors.includes(tag)} onChange={()=>setSectors(old=>old.includes(tag)?old.filter(x=>x!==tag):[...old,tag])}/>
    {SECTORS[tag]||tag}
   </label>)}
  </fieldset>
  <p className="text-xs text-muted-foreground">Tercihi kapatabilirsiniz. Bildirim için ayrıca firma doğrulaması ve geçerli üyelik gerekir. E-posta veya WhatsApp mesajı gönderilmez.</p>
  <button type="submit" disabled={busy} className="rounded-lg bg-slate-950 px-4 py-2 text-xs font-bold text-white disabled:opacity-40">Tercihleri kaydet</button>
  {error&&<p role="alert" className="text-xs text-red-700">{error}</p>}
  {notice&&<p role="status" className="text-xs text-emerald-700">{notice}</p>}
 </form>;
}

export default function TenderPreferences({ onSaved }){
 const [companies,setCompanies]=useState([]),[loading,setLoading]=useState(true),[error,setError]=useState('');
 useEffect(()=>{
  let current=true;
  base44.functions.invoke('myTenderPreferences').then(response=>{
   if(!Array.isArray(response?.data?.companies))throw new Error('Firma tercihleri alınamadı.');
   if(current)setCompanies(response.data.companies);
  }).catch(err=>{if(current)setError(err?.message||'Firma tercihleri alınamadı.');})
   .finally(()=>{if(current)setLoading(false);});
  return ()=>{current=false;};
 },[]);
 return <section className="space-y-3 rounded-xl border border-border bg-card p-5">
  <h2 className="font-bold">Firma bildirim tercihlerim</h2>
  {loading&&<p className="text-sm text-muted-foreground">Tercihler yükleniyor...</p>}
  {error&&<p role="alert" className="text-sm text-red-700">{error}</p>}
  {!loading&&!error&&companies.length===0&&<p className="text-sm text-muted-foreground">Tercih belirlemek için önce firma kaydı oluşturun.</p>}
  {companies.map(company=><PreferenceForm key={company.id} company={company} onSaved={onSaved}/>)}
 </section>;
}

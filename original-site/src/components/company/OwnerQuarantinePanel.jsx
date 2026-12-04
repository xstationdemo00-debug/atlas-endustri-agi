import { useEffect, useState } from 'react';
import { base44 } from '@/api/base44Client';
import { DOCUMENT_TYPES } from '@/lib/companyVerification';
import { loadOwnerQuarantine, withdrawOwnerQuarantine } from '@/lib/ownerQuarantine';

export default function OwnerQuarantinePanel({companyId}){
 const [rows,setRows]=useState([]);
 const [state,setState]=useState('loading');
 const [revision,setRevision]=useState(0);
 const [selected,setSelected]=useState(null);
 const [busy,setBusy]=useState(false);
 const [message,setMessage]=useState('');
 const [actionError,setActionError]=useState('');
 useEffect(()=>{
  let current=true;
  setRows([]);setState('loading');
  loadOwnerQuarantine((name,args)=>base44.functions.invoke(name,args),companyId)
   .then(items=>{if(current){setRows(items);setState('ready');}})
   .catch(()=>{if(current){setRows([]);setState('error');}});
  return ()=>{current=false;};
 },[companyId,revision]);
 function refresh(){setRows([]);setState('loading');setSelected(null);setRevision(n=>n+1);}
 async function withdraw(){
  if(!selected||busy)return;
  setBusy(true);setActionError('');setMessage('');
  try{
   await withdrawOwnerQuarantine((name,args)=>base44.functions.invoke(name,args),companyId,selected.upload_id);
   setMessage('Karantina kaydının geri çekildiği sunucu tarafından doğrulandı.');
   refresh();
  }catch{setActionError('Geri çekme doğrulanamadı. Belge kanıt kaydına bağlanmış olabilir.');}
  finally{setBusy(false);}
 }
 return <section className="space-y-3">
  <p className="rounded-lg border border-border p-3 text-sm text-muted-foreground">Özel belge yükleme ve açma henüz etkin değil. Aşağıda yalnız kendi karantina kayıtlarınız görünür. Karantina, belge onayı veya firma doğrulaması değildir.</p>
  <button type="button" disabled={busy||state==='loading'} onClick={refresh} className="rounded-lg border border-border px-3 py-2 text-sm disabled:opacity-50">Belge durumunu yenile</button>
  {state==='loading'?<p role="status" className="text-sm">Belge durumları yükleniyor...</p>
   :state==='error'?<p role="alert" className="text-sm text-destructive">Özel belge durumları alınamadı.</p>
   :DOCUMENT_TYPES.map(type=>{
    const row=rows.find(x=>x.type===type.value);
    return <div key={type.value} className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-border p-3">
     <div><p className="text-sm font-bold">{type.label} {type.required?'· Zorunlu':''}</p>
      <p className="text-xs text-muted-foreground">{row?'Karantinada · '+row.format.toUpperCase()+' · '+Math.ceil(row.size_bytes/1024)+' KiB':'Karantina kaydı yok'}</p></div>
     {row&&<button type="button" disabled={busy||Boolean(selected)} onClick={()=>{setSelected(row);setMessage('');setActionError('');}} className="rounded-lg border border-border px-3 py-2 text-xs disabled:opacity-50">Geri çek</button>}
    </div>;
   })}
  {selected&&<div className="rounded-lg border border-border p-3 space-y-2">
   <p className="text-sm">Seçilen karantina kaydını geri çekmek istiyor musunuz? Bu işlem yalnız kanıta aktarılmamış dosyayı siler.</p>
   <div className="flex flex-wrap gap-2">
    <button type="button" disabled={busy} onClick={withdraw} className="rounded-lg border border-destructive px-3 py-2 text-sm text-destructive disabled:opacity-50">Geri çekmeyi onayla</button>
    <button type="button" disabled={busy} onClick={()=>{setSelected(null);setActionError('');}} className="rounded-lg border border-border px-3 py-2 text-sm">Vazgeç</button>
   </div>
  </div>}
  {message&&<p role="status" className="text-sm">{message}</p>}
  {actionError&&<p role="alert" className="text-sm text-destructive">{actionError}</p>}
 </section>;
}

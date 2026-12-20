import { scanLabel } from '@/lib/documentScanStatus';
import { useEffect, useState } from 'react';
import { base44 } from '@/api/base44Client';
import { loadAdminQuarantine } from '@/lib/adminQuarantine';

const labels={vergi_levhasi:'Vergi levhası',ticaret_sicil:'Ticaret sicili',imza_sirkuleri:'İmza sirküleri',faaliyet_belgesi:'Faaliyet belgesi',kalite_belgesi:'Kalite belgesi',isg_belgesi:'İSG belgesi',diger:'Diğer'};
export default function AdminQuarantinePanel({userId}){
 const [rows,setRows]=useState([]);
 const [state,setState]=useState('loading');
 const [revision,setRevision]=useState(0);
 useEffect(()=>{
  let current=true;
  setRows([]);setState('loading');
  loadAdminQuarantine((name,args)=>base44.functions.invoke(name,{...args,userId}))
   .then(items=>{if(current){setRows(items);setState('ready');}})
   .catch(()=>{if(current){setRows([]);setState('error');}});
  return ()=>{current=false;};
 },[revision,userId]);
 return <section className="space-y-3 rounded-xl border border-border bg-card p-4">
  <div className="flex flex-wrap items-center justify-between gap-2">
   <h2 className="font-bold">Özel belge karantinası</h2>
   <button type="button" disabled={state==='loading'} onClick={()=>{setRows([]);setState('loading');setRevision(n=>n+1);}} className="rounded-lg border border-border px-3 py-2 text-sm disabled:opacity-50">Karantinayı yenile</button>
  </div>
  <p className="text-sm text-muted-foreground">Dosyalar karantinada tutulur. Dosya açma ve onay işlemleri kapalıdır.</p>
  {state==='loading'?<p role="status" className="text-sm">Karantina yükleniyor...</p>
   :state==='error'?<p role="alert" className="text-sm text-destructive">Karantina kuyruğu alınamadı.</p>
   :rows.length===0?<p className="text-sm text-muted-foreground">Bekleyen uygun karantina kaydı yok.</p>
   :<><p className="text-xs text-muted-foreground">Gösterilen kayıt: {rows.length} (en fazla 50)</p>
   {rows.map(row=><div key={row.upload_id} className="rounded-lg border border-border p-3 text-sm">
    <p className="break-words font-bold">{row.company_name||'Firma'}</p>
    <p>{labels[row.type]} · {row.format.toUpperCase()} · {Math.ceil(row.size_bytes/1024)} KiB</p>
    <p className="text-xs">{scanLabel(row.scan_state)}</p>
    <p className="text-xs text-muted-foreground">{new Date(row.uploaded_at).toLocaleString('tr-TR')}</p>
   </div>)}</>}
 </section>;
}

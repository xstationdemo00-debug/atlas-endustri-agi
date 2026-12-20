import { scanLabel } from '@/lib/documentScanStatus';
import { useEffect, useRef, useState } from 'react';
import { base44 } from '@/api/base44Client';
import { DOCUMENT_TYPES } from '@/lib/companyVerification';
import { loadOwnerQuarantine, withdrawOwnerQuarantine } from '@/lib/ownerQuarantine';

export default function OwnerQuarantinePanel({companyId,userId}){
 const [rows,setRows]=useState([]);
 const [state,setState]=useState('loading');
 const [revision,setRevision]=useState(0);
 const [selected,setSelected]=useState(null);
 const [busy,setBusy]=useState(false);
 const [message,setMessage]=useState('');
 const [actionError,setActionError]=useState('');
 const [uploadType,setUploadType]=useState('vergi_levhasi'),[file,setFile]=useState(null),[consent,setConsent]=useState(false);
 const lock=useRef(false),mounted=useRef(true),picker=useRef(null);
 useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
 const invoke=(name,args)=>base44.functions.invoke(name,{...args,userId});
 async function upload(){
  if(lock.current||busy||state!=='ready'||!userId||!file||!consent||selected||rows.some(x=>x.type===uploadType))return;
  lock.current=true;setBusy(true);setActionError('');setMessage('');
  try{
   if(file.size<1||file.size>10485760)throw Error('size');
   const bytes=new Uint8Array(await file.arrayBuffer());
   if(!mounted.current)return;
   await invoke('uploadCompanyQuarantine',{company_id:companyId,type:uploadType,bytes,confirm:true});
   if(mounted.current){setFile(null);setConsent(false);if(picker.current)picker.current.value='';setMessage('Karantina makbuzu doğrulandı. Belge onaylanmadı.');refresh();}
  }catch{if(mounted.current)setActionError('Yükleme doğrulanamadı. Dosyayı ve bağlantıyı kontrol edin; kaydı yenileyin.');}
  finally{lock.current=false;if(mounted.current)setBusy(false);}
 }
 useEffect(()=>{
  let current=true;
  setRows([]);setState('loading');
  loadOwnerQuarantine(invoke,companyId)
   .then(items=>{if(current){setRows(items);setState('ready');}})
   .catch(()=>{if(current){setRows([]);setState('error');}});
  return ()=>{current=false;};
 },[companyId,userId,revision]);
 function refresh(){setRows([]);setState('loading');setSelected(null);setRevision(n=>n+1);}
 async function withdraw(){
  if(!selected||busy||lock.current)return;
  lock.current=true;setBusy(true);setActionError('');setMessage('');
  try{
   await withdrawOwnerQuarantine(invoke,companyId,selected.upload_id);
   setMessage('Karantina kaydının geri çekildiği sunucu tarafından doğrulandı.');
   refresh();
  }catch{setActionError('Geri çekme doğrulanamadı. Belge kanıt kaydına bağlanmış olabilir.');}
  finally{lock.current=false;if(mounted.current)setBusy(false);}
 }
 return <section className="space-y-3">
  <p className="rounded-lg border border-border p-3 text-sm text-muted-foreground">Özel dosya yalnız karantinaya gönderilir. Dosya açma ve otomatik firma onayı kapalıdır. Sadece yükleme yetkiniz olan şirket belgelerini kullanın.</p>
  <button type="button" disabled={busy||state==='loading'} onClick={refresh} className="rounded-lg border border-border px-3 py-2 text-sm disabled:opacity-50">Belge durumunu yenile</button>
  {state==='loading'?<p role="status" className="text-sm">Belge durumları yükleniyor...</p>
   :state==='error'?<p role="alert" className="text-sm text-destructive">Özel belge durumları alınamadı.</p>
   :DOCUMENT_TYPES.map(type=>{
    const row=rows.find(x=>x.type===type.value);
    return <div key={type.value} className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-border p-3">
     <div><p className="text-sm font-bold">{type.label} {type.required?'· Zorunlu':''}</p>
      <p className="text-xs text-muted-foreground">{row?'Karantinada · '+row.format.toUpperCase()+' · '+Math.ceil(row.size_bytes/1024)+' KiB':'Karantina kaydı yok'}</p>{row&&<p className="text-xs">{scanLabel(row.scan_state)}</p>}</div>
     {row&&<button type="button" disabled={busy||Boolean(selected)} onClick={()=>{setSelected(row);setMessage('');setActionError('');}} className="rounded-lg border border-border px-3 py-2 text-xs disabled:opacity-50">Geri çek</button>}
    </div>;
   })}
  {state==='ready'&&userId&&<div className="rounded-lg border border-border p-3 space-y-2">
   <h3 className="font-semibold">Özel şirket belgesini karantinaya al</h3>
   <label className="block text-sm">Belge türü<select className="block w-full rounded border border-border bg-card p-2" value={uploadType} disabled={busy} onChange={e=>{setUploadType(e.target.value);setFile(null);setConsent(false);}}>{DOCUMENT_TYPES.map(x=><option key={x.value} value={x.value}>{x.label}</option>)}</select></label>
   {rows.some(x=>x.type===uploadType)?<p className="text-sm">Bu türde kayıt var. Değiştirmek için önce uygun kaydı geri çekin.</p>:<>
   <label className="block text-sm">PDF, PNG, JPEG veya WEBP · en fazla 10 MiB<input key={uploadType} ref={picker} type="file" accept=".pdf,.png,.jpg,.jpeg,.webp" disabled={busy} className="block w-full text-sm" onChange={e=>{setFile(e.target.files?.[0]||null);setConsent(false);}}/></label>
   <label className="flex items-start gap-2 text-sm"><input type="checkbox" checked={consent} disabled={busy} onChange={e=>setConsent(e.target.checked)}/>Bu şirket belgesini özel karantinaya gönderme yetkim var. Belgenin henüz doğrulanmayacağını biliyorum.</label>
   <button type="button" disabled={busy||!file||!consent||Boolean(selected)} onClick={upload} className="rounded border border-border px-3 py-2 text-sm disabled:opacity-50">Karantinaya gönder</button></>}
  </div>}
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

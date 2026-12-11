import {useEffect,useRef,useState} from 'react';
import {base44} from '@/api/base44Client';

export default function PrivateTenderDraftCreate({userId,rows}){
 const [title,setTitle]=useState('');
 const [busy,setBusy]=useState(false);
 const [receipt,setReceipt]=useState(null);
 const [error,setError]=useState('');
 const attempt=useRef(null);
 const locked=useRef(false);
 const active=useRef(true);
 useEffect(()=>{active.current=true;return()=>{active.current=false;};},[]);
 async function save(){
  if(locked.current||!title.trim()||!userId||receipt)return;
  locked.current=true;setBusy(true);setError('');
  try{
   const fingerprint=JSON.stringify([userId,title.trim(),rows]);
   if(attempt.current?.fingerprint!==fingerprint)attempt.current={fingerprint,id:crypto.randomUUID()};
   const {data}=await base44.functions.invoke('createPrivateTenderDraft',{userId,requestId:attempt.current.id,title,rows});
   if(active.current)setReceipt(data);
  }catch{
   if(active.current)setError('Taslak kaydı doğrulanamadı. Aynı içerikle yeniden deneyebilirsiniz.');
  }finally{locked.current=false;if(active.current)setBusy(false);}
 }
 return <div className="space-y-2 rounded-lg border border-border p-3">
  <h3 className="text-sm font-bold">Özel sunucu taslağı oluştur</h3>
  <p className="text-xs text-muted-foreground">Yalnız başlık ve önizlenen kalemler kaydedilir. Kaynak dosya saklanmaz; doğrulama, teknik onay ve yayın yapılmaz.</p>
  <label className="block text-sm">Taslak başlığı
   <input className="block w-full rounded border border-border bg-card p-2" value={title} maxLength={180} disabled={busy||!!receipt} onChange={e=>{setTitle(e.target.value);setError('');}}/>
  </label>
  <button type="button" className="rounded border border-border px-3 py-2 text-sm disabled:opacity-50" disabled={busy||!title.trim()||!!receipt||!userId} onClick={save}>{busy?'Kaydediliyor…':'Özel taslağı kaydet'}</button>
  {error&&<p role="alert" className="text-sm text-destructive">{error}</p>}
  {receipt&&<p role="status" className="break-all text-sm">Özel taslak makbuzu: {receipt.id} ({receipt.item_count} kalem, kontrol bekliyor). Aşağıdaki taslak listesini yenileyerek okuyabilirsiniz.</p>}
 </div>;
}

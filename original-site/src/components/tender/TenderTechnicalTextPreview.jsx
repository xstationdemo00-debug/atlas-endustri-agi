import { useRef, useState } from 'react';
import { matchTechnicalText } from '@/lib/technicalText';

export default function TenderTechnicalTextPreview({items}){
 const picker=useRef(null);
 const [result,setResult]=useState(null);
 const [busy,setBusy]=useState(false);
 const [error,setError]=useState('');
 async function choose(file){
  setResult(null);setError('');
  if(!file)return;
  if(!/\.txt$/i.test(file.name)||file.size<1||file.size>1000000){
   setError('Yalnız UTF-8 TXT, en fazla 1 MB.');
   if(picker.current)picker.current.value='';
   return;
  }
  setBusy(true);
  try{
   const source=new TextDecoder('utf-8',{fatal:true}).decode(await file.arrayBuffer());
   setResult(matchTechnicalText(source,items));
  }catch(err){
   setError(err instanceof TypeError?'Dosya UTF-8 olarak okunamadı.':err.message||'Teknik metin okunamadı.');
  }finally{setBusy(false);if(picker.current)picker.current.value='';}
 }
 return <section className="space-y-3 rounded-lg border border-border p-3">
  <h3 className="font-bold text-sm">Teknik şartname – yerel poz eşleştirmesi</h3>
  <p className="text-xs text-muted-foreground">UTF-8 TXT dosyasındaki her teknik tariften önce ayrı satırda [POZ: A.01] veya GASKİ.BO.01 başlığı kullanın. Benzerlik tahmini yapılmaz. Kaynak metin sadece bellekte kalır; teknik onay, dosya bağlantısı veya kalıcı kayıt oluşmaz.</p>
  <div className="flex flex-wrap gap-2">
   <label className="rounded-lg border border-border px-3 py-2 text-sm font-bold cursor-pointer">
    {busy?'Okunuyor…':'Teknik TXT seç'}
    <input ref={picker} className="sr-only" type="file" accept=".txt,text/plain" disabled={busy} onChange={e=>choose(e.target.files?.[0])}/>
   </label>
   {result&&<button type="button" disabled={busy} className="rounded-lg border border-border px-3 py-2 text-sm" onClick={()=>{setResult(null);setError('');}}>Teknik önizlemeyi temizle</button>}
  </div>
  {error&&<p role="alert" className="text-sm text-destructive">{error}</p>}
  {result&&<div className="space-y-2">
   <p role="status" className="text-sm font-bold">{result.clauses_found} kaynak başlığı · {result.matched_to_items} benzersiz eşleşme</p>
   {result.duplicate_source_codes.length>0&&<p className="text-xs text-destructive break-words">Tekrar nedeniyle eşleştirilmedi: {result.duplicate_source_codes.join(', ')}</p>}
   {result.unmatched_codes.length>0&&<p className="text-xs break-words">Cetvelde olmayan kodlar: {result.unmatched_codes.join(', ')}</p>}
   {result.missing_item_codes.length>0&&<p className="text-xs break-words">Benzersiz teknik tarifi bulunmayan kalemler: {result.missing_item_codes.join(', ')}</p>}
   {result.matches.map(row=><details key={row.code} className="rounded-lg border border-border p-2 text-xs">
    <summary className="cursor-pointer font-bold">{row.code} · kaynak satır {row.source_line} · kontrol bekliyor</summary>
    <p className="mt-2 max-h-60 overflow-y-auto whitespace-pre-wrap break-words">{row.source_text}</p>
   </details>)}
  </div>}
 </section>;
}

import { useRef, useState } from 'react';
import { parseTenderCsv } from '@/lib/tenderCsv';
import { FileUp, Loader2 } from 'lucide-react';
import PrivateTenderDraftCreate from '@/components/tender/PrivateTenderDraftCreate';
import TenderTechnicalTextPreview from '@/components/tender/TenderTechnicalTextPreview';

export default function TenderCsvPreview({userId}){
 const picker=useRef(null);
 const [rows,setRows]=useState([]);
 const [error,setError]=useState('');
 const [fileName,setFileName]=useState('');
 const [busy,setBusy]=useState(false);
 const [done,setDone]=useState(false);
 async function choose(file){
  setRows([]);setError('');setDone(false);setFileName('');
  if(!file)return;
  if(!/\.csv$/i.test(file.name)||file.size<1||file.size>1000000){setError('Yalnız UTF-8 CSV, en fazla 1 MB.');return;}
  setBusy(true);
  try{
   const text=new TextDecoder('utf-8',{fatal:true}).decode(await file.arrayBuffer());
   setRows(parseTenderCsv(text));setFileName(file.name);setDone(true);
  }catch(err){setError(err instanceof TypeError?'Dosya UTF-8 olarak okunamadı.':err.message||'CSV okunamadı.');}
  finally{setBusy(false);if(picker.current)picker.current.value='';}
 }
 return <section className="space-y-3 rounded-xl border border-border bg-card p-5">
  <h2 className="text-base font-bold">İhale cetveli – yerel CSV ön analizi</h2>
  <p className="text-sm text-muted-foreground">Dosya tarayıcı belleğinde işlenir. Yalnız açık taslak kaydetme işlemi yapılandırılmış kalemleri sunucuya yollar; kaynak dosya, paket, fiyat, teknik onay veya yayın oluşturmaz.</p>
  <p className="text-xs break-words">Başlık: <code>poz_kodu;aciklama;birim;miktar</code>. UTF-8, en fazla 1 MB / 200 kalem. Türkçe ondalık virgülü için noktalı virgül kullanın.</p>
  <p className="text-xs text-muted-foreground">Örnek: <code>A.01;Çelik konstrüksiyon;kg;125,5</code></p>
  <div className="flex flex-wrap gap-2">
   <label className="inline-flex cursor-pointer items-center gap-2 rounded-lg border border-border px-4 py-2 text-sm font-bold">
    {busy?<Loader2 size={16} className="animate-spin"/>:<FileUp size={16}/>} CSV seç
    <input ref={picker} type="file" accept=".csv,text/csv" className="sr-only" disabled={busy} onChange={e=>choose(e.target.files?.[0])}/>
   </label>
   {done&&<button type="button" onClick={()=>{setRows([]);setFileName('');setDone(false);setError('');}} className="rounded-lg border border-border px-3 py-2 text-sm">Önizlemeyi temizle</button>}
  </div>
  {error&&<p role="alert" className="text-sm text-destructive">{error}</p>}
  {done&&<>
   <p role="status" className="break-all text-sm font-semibold">{fileName}: {rows.length} taslak iş kalemi. Tümü kontrol bekliyor.</p>
   <div className="overflow-x-auto"><table className="w-full text-left text-xs">
    <thead><tr>{['Poz','Açıklama','Birim','Miktar','Durum'].map(x=><th key={x} className="border-b border-border p-2">{x}</th>)}</tr></thead>
    <tbody>{rows.map(row=><tr key={row.code} className="border-b border-border"><td className="p-2">{row.code}</td><td className="min-w-36 p-2 whitespace-pre-wrap break-words">{row.description}</td><td className="p-2">{row.unit}</td><td className="p-2">{row.quantity.toLocaleString('tr-TR',{maximumFractionDigits:6})}</td><td className="p-2">Kontrol bekliyor</td></tr>)}</tbody>
   </table></div>
   <PrivateTenderDraftCreate key={fileName} userId={userId} rows={rows} />
   <TenderTechnicalTextPreview items={rows} />
  </>}
 </section>;
}

import {useEffect,useRef,useState} from 'react';
import {sourceByteCount} from '@/lib/privateTenderSourceActions';
import {base44} from '@/api/base44Client';
export default function PrivateTenderTechnical({userId,draft}){
 const [data,setData]=useState(null);
 const [error,setError]=useState(false);
 const [version,refresh]=useState(0);
 const [kind,setKind]=useState('technical_txt');
 const [file,setFile]=useState(null);
 const [busy,setBusy]=useState(false);
 const [actionError,setActionError]=useState('');
 const [notice,setNotice]=useState('');
 const [csvResult,setCsvResult]=useState(null);
 const lock=useRef(false);
 const mounted=useRef(true);
 const picker=useRef(null);
 useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
 async function act(action){
  if(lock.current||!data||!userId)return;
  if(action==='stage'&&(!file||data.sources.some(x=>x.kind===kind)))return;
  if(action==='match'&&(!data.sources.some(x=>x.kind==='technical_txt')||data.state!=='not_run'))return;
  if(action==='compare'&&!data.sources.some(x=>x.kind==='quantity_csv'))return;
  if(!['stage','match','compare'].includes(action))return;
  lock.current=true;setBusy(true);setActionError('');setNotice('');setCsvResult(null);
  try{
   if(action==='stage'){
    const ext=kind==='quantity_csv'?/\.csv$/i:/\.txt$/i;
    if(!ext.test(file.name)||file.size<1||file.size>1000000)throw new Error('file');
    const text=new TextDecoder('utf-8',{fatal:true,ignoreBOM:true}).decode(await file.arrayBuffer());
    if(!mounted.current)return;
    if(sourceByteCount(text)!==file.size)throw new Error('bytes');
    await base44.functions.invoke('stagePrivateTenderSource',{userId,id:draft.id,kind,text});
    if(mounted.current){setNotice('Kaynak metni makbuzu doğrulandı; belge onaylanmadı.');setFile(null);if(picker.current)picker.current.value='';}
   }else if(action==='compare'){
    const {data:result}=await base44.functions.invoke('comparePrivateTenderCsv',{userId,id:draft.id,itemCount:draft.items.length});
    if(mounted.current)setCsvResult(result);
    return;
   }else{
    await base44.functions.invoke('matchPrivateTenderTechnical',{userId,id:draft.id,itemCount:draft.items.length});
    if(mounted.current)setNotice('Eşleştirme makbuzu doğrulandı; sonuç inceleme bekliyor.');
   }
   if(mounted.current){setData(null);setError(false);refresh(v=>v+1);}
  }catch{
   if(mounted.current)setActionError(action==='compare'?'CSV karşılaştırması yapılamadı; kaynak hatalı veya erişim reddedilmiş olabilir.':'İşlem doğrulanamadı. Aynı kaynağı yeniden denemeden önce sonucu yenileyin; kaynak onaylanmadı.');
  }finally{lock.current=false;if(mounted.current)setBusy(false);}
 }
 useEffect(()=>{
  let active=true;setData(null);setError(false);
  base44.functions.invoke('getPrivateTenderTechnical',{userId,id:draft.id,items:draft.items})
   .then(({data})=>{if(active)setData(data);}).catch(()=>{if(active)setError(true);});
  return ()=>{active=false;};
 },[userId,draft,version]);
 return <section className="space-y-3 rounded-lg border border-border p-3">
  <h3 className="font-semibold">Özel teknik eşleşme sonucu</h3>
  <p className="text-xs text-muted-foreground">Kaynak metni ve eşleştirme yalnız özel taslağa kaydedilir. Kaynak doğrulaması, teknik onay veya yayın değildir.</p>
  <button type="button" className="rounded border border-border px-3 py-2 text-sm" disabled={busy} onClick={()=>{setCsvResult(null);setData(null);setError(false);refresh(v=>v+1);}}>Teknik sonucu yenile</button>
  {notice&&<p role="status" className="text-sm">{notice}</p>}
  {actionError&&<p role="alert" className="text-sm text-destructive">{actionError}</p>}
  {data&&<div className="space-y-2 rounded border border-border p-3">
   <h4 className="text-sm font-semibold">Özel kaynak metni ekle</h4>
   <p className="text-xs">UTF-8 CSV veya TXT, en fazla 1 MB. Kaynak türü başına tek kayıt; mevcut kaynak sessizce değiştirilemez. Dosya adı aktarılmaz. Yalnız yetkili olduğunuz metni seçin.</p>
   <label className="block text-sm">Kaynak türü
    <select className="block w-full rounded border border-border bg-card p-2" value={kind} disabled={busy} onChange={e=>{setKind(e.target.value);setFile(null);setActionError('');}}>
     <option value="technical_txt">Teknik TXT</option><option value="quantity_csv">Cetvel CSV</option>
    </select>
   </label>
   {data.sources.some(x=>x.kind===kind)?<p className="text-sm">Bu türde kaynak zaten kayıtlı.</p>:<>
    <label className="block text-sm">Kaynak dosyası
     <input key={kind} ref={picker} type="file" className="block w-full text-sm" accept={kind==='quantity_csv'?'.csv,text/csv':'.txt,text/plain'} disabled={busy} onChange={e=>{setFile(e.target.files?.[0]||null);setActionError('');}}/>
    </label>
    <button type="button" className="rounded border border-border px-3 py-2 text-sm disabled:opacity-50" disabled={busy||!file} onClick={()=>act('stage')}>Kaynak metnini özel taslağa kaydet</button>
   </>}
   {data.state==='not_run'&&data.sources.some(x=>x.kind==='technical_txt')&&<button type="button" className="block rounded border border-border px-3 py-2 text-sm disabled:opacity-50" disabled={busy} onClick={()=>act('match')}>Kayıtlı TXT ile eşleştirmeyi başlat</button>}
   {data.sources.some(x=>x.kind==='quantity_csv')&&<button type="button" className="block rounded border border-border px-3 py-2 text-sm disabled:opacity-50" disabled={busy} onClick={()=>act('compare')}>Kayıtlı CSV ile taslağı karşılaştır</button>}
   {csvResult&&<div role="status" className="space-y-1 text-sm">
    <p className="font-semibold">{csvResult.state==='consistent'?'CSV ve taslak kalemleri tutarlı.':csvResult.state==='different'?'CSV ve taslak arasında fark var.':'Kayıtlı CSV bulunamadı.'}</p>
    <p>Kaynak kalem: {csvResult.source_count??'—'} · Taslak kalem: {csvResult.draft_count}</p>
    <p className="text-xs">Bu karşılaştırma yalnız kalem içeriğini kapsar; resmî kaynak doğrulaması, teknik onay veya yayın değildir.</p>
   </div>}
   {busy&&<p role="status">İşlem sürüyor…</p>}
  </div>}
  {error?<p role="alert">Teknik sonuç yüklenemedi veya doğrulanamadı.</p>:!data?<p role="status">Teknik sonuç yükleniyor…</p>:<>
   {data.sources.length===0?<p className="text-sm">Kaynak metni kayıtlı değil.</p>:<ul className="text-sm">{data.sources.map(x=><li key={x.kind}>{x.kind==='quantity_csv'?'CSV cetveli':'TXT teknik tarif'}: {x.byte_count.toLocaleString('tr-TR')} bayt — inceleme bekliyor</li>)}</ul>}
   {data.state==='not_run'?<p className="text-sm">Sunucu eşleştirmesi henüz yapılmadı.</p>:<>
    <p className="text-sm font-semibold">{data.result.clauses_found} tarif başlığı, {data.result.matches.length} eşleşme — kontrol bekliyor.</p>
    {data.result.matches.length===0?<p>Eşleşen tarif yok.</p>:<div className="space-y-2">{data.result.matches.map(x=><details key={x.code} className="rounded border border-border p-2"><summary className="break-all text-sm font-medium">{x.code} · kaynak satırı {x.source_line}</summary><p className="mt-2 whitespace-pre-wrap break-words text-sm">{x.source_text}</p></details>)}</div>}
    {[['Tekrarlanan pozlar',data.result.duplicate_source_codes],['Cetvelde bulunmayan pozlar',data.result.unmatched_codes],['Tarifi eksik veya belirsiz kalemler',data.result.missing_item_codes]].map(([label,codes])=><p key={label} className="break-all text-sm"><strong>{label}:</strong> {codes.length?codes.join(', '):'Yok'}</p>)}
   </>}
  </>}
 </section>;
}

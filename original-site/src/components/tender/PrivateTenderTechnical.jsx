import {useEffect,useState} from 'react';
import {base44} from '@/api/base44Client';
export default function PrivateTenderTechnical({userId,draft}){
 const [data,setData]=useState(null);
 const [error,setError]=useState(false);
 const [version,refresh]=useState(0);
 useEffect(()=>{
  let active=true;setData(null);setError(false);
  base44.functions.invoke('getPrivateTenderTechnical',{userId,id:draft.id,items:draft.items})
   .then(({data})=>{if(active)setData(data);}).catch(()=>{if(active)setError(true);});
  return ()=>{active=false;};
 },[userId,draft,version]);
 return <section className="space-y-3 rounded-lg border border-border p-3">
  <h3 className="font-semibold">Özel teknik eşleşme sonucu</h3>
  <p className="text-xs text-muted-foreground">Salt okunur. Kaynak doğrulaması, teknik onay veya yayın değildir.</p>
  <button type="button" className="rounded border border-border px-3 py-2 text-sm" onClick={()=>{setData(null);setError(false);refresh(v=>v+1);}}>Teknik sonucu yenile</button>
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

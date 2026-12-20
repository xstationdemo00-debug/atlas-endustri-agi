import PrivateTenderTechnical from '@/components/tender/PrivateTenderTechnical';
import {useEffect,useRef,useState} from 'react';
import {base44} from '@/api/base44Client';
export default function PrivateTenderDrafts({userId}){
 const [version,refresh]=useState(0);
 const [list,setList]=useState(null);
 const [selected,select]=useState('');
 const [detail,setDetail]=useState(null);
 const [error,setError]=useState('');
 const [detailError,setDetailError]=useState('');
 const [confirm,setConfirm]=useState('');
 const [deleting,setDeleting]=useState(false);
 const [deleteError,setDeleteError]=useState('');
 const [deleted,setDeleted]=useState('');
 const locked=useRef(false);
 const mounted=useRef(true);
 useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
 async function remove(){
  if(locked.current||!detail||detail.id!==selected||confirm!=='SİL'||!userId)return;
  locked.current=true;setDeleting(true);setDeleteError('');setDeleted('');
  try{
   const {data}=await base44.functions.invoke('deletePrivateTenderDraft',{id:selected,userId,confirm});
   if(mounted.current){setDeleted('Silme makbuzu doğrulandı. Kaynak: '+data.removed_sources+'; teknik sonuç: '+(data.removed_technical?'kaldırıldı':'yok'));setConfirm('');setList(null);select('');setDetail(null);refresh(v=>v+1);}
  }catch{if(mounted.current)setDeleteError('Silme doğrulanamadı. Aynı işlem yeniden denenebilir; önce sonucu kontrol edin.');}
  finally{locked.current=false;if(mounted.current)setDeleting(false);}
 }
 useEffect(()=>{
  let active=true;setList(null);select('');setDetail(null);setError('');setDetailError('');
  base44.functions.invoke('listPrivateTenderDrafts',{userId}).then(({data})=>{if(active)setList(data);}).catch(()=>{if(active)setError('Özel taslaklar yüklenemedi.');});
  return ()=>{active=false;};
 },[version,userId]);
 useEffect(()=>{
  let active=true;setDetail(null);setDetailError('');
  if(selected)base44.functions.invoke('getPrivateTenderDraft',{id:selected,userId}).then(({data})=>{if(active)setDetail(data);}).catch(()=>{if(active)setDetailError('Taslak detayı yüklenemedi.');});
  return ()=>{active=false;};
 },[selected,version,userId]);
 return <section className="space-y-3 rounded-xl border border-border bg-card p-5">
  <h2 className="font-bold">Özel sunucu taslaklarım</h2>
  <p className="text-sm text-muted-foreground">Yalnız kendi taslaklarınız. Kaynak belge doğrulaması, teknik onay, düzenleme ve yayın bu panelde yapılmaz.</p>
  <button type="button" className="rounded-lg border border-border px-3 py-2 text-sm" disabled={deleting} onClick={()=>{setConfirm('');setDeleteError('');setDeleted('');setList(null);select('');setDetail(null);refresh(v=>v+1);}}>Taslakları yenile</button>
  {deleted&&<p role="status" className="text-sm">{deleted}</p>}
  {deleteError&&<p role="alert" className="text-sm text-destructive">{deleteError}</p>}
  {error?<p role="alert">{error}</p>:list===null?<p role="status">Taslaklar yükleniyor…</p>:list.length===0?<p>Özel taslak bulunamadı.</p>:<label className="block text-sm">Taslak seç
   <select className="block w-full rounded border border-border bg-card p-2" value={selected} disabled={deleting} onChange={e=>{setConfirm('');setDeleteError('');setDeleted('');setDetail(null);setDetailError('');select(e.target.value);}}>
    <option value="">Seçiniz</option>{list.map(x=><option key={x.id} value={x.id}>{x.title} ({x.item_count} kalem)</option>)}
   </select></label>}
  {detailError?<p role="alert">{detailError}</p>:selected&&!detail?<p role="status">Detay yükleniyor…</p>:detail&&detail.id===selected?<div className="overflow-x-auto"><table className="w-full text-left text-xs"><thead><tr>{['Poz','Açıklama','Birim','Miktar','Durum'].map(x=><th key={x} className="p-2">{x}</th>)}</tr></thead><tbody>{detail.items.map(x=><tr key={x.position_no} className="border-t border-border"><td className="p-2">{x.code}</td><td className="min-w-36 whitespace-pre-wrap break-words p-2">{x.description}</td><td className="p-2">{x.unit}</td><td className="p-2">{x.quantity.toLocaleString('tr-TR',{maximumFractionDigits:6})}</td><td className="p-2">Kontrol bekliyor</td></tr>)}</tbody></table></div>:null}
  {detail&&detail.id===selected&&!deleting&&<PrivateTenderTechnical key={selected+'-'+version} userId={userId} draft={detail}/>}
  {detail&&detail.id===selected&&<div className="space-y-2 rounded border border-border p-3">
   <h3 className="font-semibold">Özel taslağı sil</h3>
   <p className="text-sm">Taslak, bağlı kaynak metinleri ve teknik eşleşme sonucu uygulama veritabanından kaldırılır. Bu işlem geri alınamaz. İçeriksiz işlem kaydı saklanır; yedeklerin fiziksel silinmesi bu işlemin kapsamında değildir.</p>
   <label className="block text-sm">Onaylamak için SİL yazın
    <input className="block w-full rounded border border-border bg-card p-2" value={confirm} disabled={deleting} onChange={e=>setConfirm(e.target.value)}/>
   </label>
   <button type="button" className="rounded border border-border px-3 py-2 text-sm disabled:opacity-50" disabled={deleting||confirm!=='SİL'} onClick={remove}>{deleting?'Siliniyor…':'Taslağı ve kaynaklarını sil'}</button>
  </div>}
 </section>;
}

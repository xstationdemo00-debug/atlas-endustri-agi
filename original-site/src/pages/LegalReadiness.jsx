import { useEffect, useState, useRef } from 'react';
import { Link } from 'react-router-dom';
import { ArrowUpRight, RefreshCw, ShieldAlert } from 'lucide-react';
import { legalReadinessSummary } from '@/lib/legalReadiness';
import { legalReviewRefreshed } from '@/lib/legalReadinessMutation';
import { base44 } from '@/api/base44Client';
import { useAuth } from '@/lib/AuthContext';
const STATUSES=[['todo','Yapılacak'],['in_review','Uzman incelemesi'],['in_progress','Üzerinde çalışılıyor'],['done','Tamamlandığı bildirildi (doğrulanmadı)'],['not_applicable','Muafiyet beyanı (doğrulanmadı)']];
const PRIORITIES={critical:'Kritik',high:'Yüksek',normal:'Orta'};
export default function LegalReadiness(){
 const {user}=useAuth();
 const admin=user?.role==='admin';
 if(!admin||!user?.id)return <div className="rounded-xl border bg-card p-8"><ShieldAlert/><h1 className="mt-4 font-bold">Yasal hazırlık yönetimi</h1><p className="mt-2 text-sm text-muted-foreground">Bu bölüm yalnızca sistem yöneticisine açıktır.</p></div>;
 return <LegalReadinessAdmin key={user.id} userId={user.id}/>;
}
function LegalReadinessAdmin({userId}){
 const [rows,setRows]=useState([]);
 const [error,setError]=useState('');
 const [notice,setNotice]=useState('');
 const [busy,setBusy]=useState(false);
 const [loadedFor,setLoadedFor]=useState(null);
 const sequence=useRef(0);
 const locked=useRef(false);
 const active=useRef(false);
 async function load(receipt=null){
  const request=++sequence.current;
  setRows([]);setLoadedFor(null);setError('');setNotice('');
  try{
   const result=await base44.functions.invoke('legalReadinessPreview',{userId});
   if(request!==sequence.current||!active.current)return;
   if(receipt&&!legalReviewRefreshed(result.data,receipt))throw Error('Yenilenen kayıt makbuzla eşleşmedi.');
   setRows(result.data);setLoadedFor(userId);
   if(receipt)setNotice('İnceleme aşaması kaydedildi ve yeniden okundu. Resmî onay değildir.');
  }catch(e){if(request===sequence.current&&active.current)setError(receipt?'Sunucu yanıtı alındı ancak güncel kayıt doğrulanamadı. Yenileyip kontrol edin.':'Yasal hazırlık kayıtları yüklenemedi.');}
 }
 useEffect(()=>{active.current=true;load();return()=>{active.current=false;sequence.current++;};},[userId]);
 async function update(item,stage,confirmed){
  if(locked.current||!active.current||loadedFor!==userId||!item.review_version||confirmed!==true||stage===item.status)return;
  locked.current=true;setBusy(true);setError('');setNotice('');
  const request=sequence.current;
  try{
   const result=await base44.functions.invoke('legalReviewStage',{userId,id:item.id,updated_at:item.review_version,stage,confirm:confirmed});
   if(request===sequence.current&&active.current)await load(result.data);
  }catch(e){if(request===sequence.current&&active.current){setRows([]);setLoadedFor(null);setError('İnceleme kaydı doğrulanamadı. Yenileyip kontrol edin.');}}
  finally{locked.current=false;if(active.current)setBusy(false);}
 }
 const visibleRows=loadedFor===userId?rows:[];
 const {total,reportedDone,critical}=legalReadinessSummary(visibleRows);
 return <div className="mx-auto max-w-7xl space-y-5">
  <header><p className="text-xs font-bold uppercase text-amber-700">Atlas Endüstri Ağı · Kurumsal hazırlık</p><h1 className="mt-1 text-2xl font-black">Pilot Lansman ve Yasal Hazırlık</h1><p className="mt-2 text-sm text-muted-foreground">İşletme, vergi, sözleşme, KVKK, İYS ve proje taahhüdüne geçiş hazırlıklarını kaynaklarıyla yönetir.</p></header>
  <div className="grid gap-3 sm:grid-cols-3">{[['Toplam hazırlık',total],['Bildirilen tamamlanma',reportedDone],['Kritik inceleme konusu',critical]].map(([name,count])=><div key={name} className="rounded-xl border bg-card p-4"><p className="text-xs text-muted-foreground">{name}</p><p className="mt-2 text-3xl font-black">{count}</p></div>)}</div>
  <div className="rounded-xl border border-amber-300 bg-amber-50 p-4 text-sm leading-6 text-amber-950"><ShieldAlert size={18} className="mr-2 inline"/>Yalnız çalışma ve inceleme aşaması değiştirilebilir. Resmî belge doğrulaması, muafiyet ve tamamlanma onayı henüz bağlı değildir. Web sitesinin yayında olması, işletme tescili, vergi kaydı, İŞKUR izni, sigorta, ihaleye katılım veya ticari hizmet yetkisi anlamına gelmez. Ücretli sözleşme ve tahsilat öncesi ilgili kritik maddeler fiilen tamamlanmalı; burada inceleme aşamasını değiştirmek tek başına yeterli değildir.</div>
  <div className="flex flex-wrap justify-between gap-3"><Link to="/hizmetler" className="inline-flex items-center gap-2 rounded-lg border bg-card px-3 py-2 text-sm font-semibold">Pilot hizmet sayfası <ArrowUpRight size={15}/></Link><button onClick={()=>load()} disabled={busy} className="inline-flex items-center gap-2 rounded-lg border bg-card px-3 py-2 text-sm font-semibold"><RefreshCw size={16}/> Yenile</button></div>
  {error&&<p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-900">{error}</p>}
  {notice&&<p role="status" className="rounded-lg border p-3 text-sm">{notice}</p>}
  <div className="space-y-3">{visibleRows.map(item=><article className="rounded-xl border bg-card p-4 sm:p-5" key={item.id}>
   <div className="flex flex-wrap items-start justify-between gap-3"><div className="max-w-3xl"><p className="text-xs font-bold uppercase tracking-wide text-amber-700">{item.category} · {PRIORITIES[item.priority]||item.priority} öncelik</p><h2 className="mt-1 text-base font-bold">{item.title}</h2><p className="mt-2 text-sm leading-6 text-muted-foreground">{item.description}</p></div><span className={'rounded-full px-3 py-1 text-xs font-bold '+(item.status==='done'?'bg-amber-100 text-amber-900':'bg-muted')}>{STATUSES.find(x=>x[0]===item.status)?.[1]||'Yapılacak'}</span></div>
   <div className="mt-4 flex flex-wrap gap-3 text-xs"><span>Sorumlu uzman: {item.responsible||'Atanmadı'}</span>{item.blocks_paid_operations&&<span className="font-bold text-amber-700">Ücretli operasyon ön koşulu</span>}{item.official_url&&<a href={item.official_url} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 font-semibold text-amber-700 underline">Resmî kaynak <ArrowUpRight size={12}/></a>}</div>
   <p className="mt-4 border-t pt-4 text-sm">İnceleme notu: {item.notes||'Not yok'}</p>
   {item.review_version&&<form key={item.id+'-'+item.review_version} className="mt-4 grid gap-2 border-t pt-4" onSubmit={e=>{e.preventDefault();const f=e.currentTarget;update(item,f.elements.stage.value,f.elements.confirm.checked);}}>
    <label className="text-xs font-bold">İnceleme aşaması<select name="stage" aria-label={'İnceleme aşaması: '+item.title} defaultValue={item.status} disabled={busy} className="mt-1 block w-full rounded-md border bg-background p-2 text-sm">{STATUSES.slice(0,3).map(([value,label])=><option key={value} value={value}>{label}</option>)}</select></label>
    <label className="flex items-start gap-2 text-xs"><input type="checkbox" name="confirm" required disabled={busy}/>Yalnız inceleme aşamasını değiştirdiğimi, resmî onay vermediğimi kabul ediyorum.</label>
    <button type="submit" disabled={busy} className="w-fit rounded-lg border px-3 py-2 text-sm font-semibold">İnceleme aşamasını kaydet</button>
   </form>}
  </article>)}</div>
  {loadedFor!==userId&&!error&&<p role="status" className="rounded-xl border p-6 text-sm text-muted-foreground">Yasal hazırlık kayıtları yükleniyor.</p>}
  {loadedFor===userId&&visibleRows.length===0&&!error&&<p className="rounded-xl border p-6 text-sm text-muted-foreground">Yasal hazırlık kaydı bulunamadı.</p>}
 </div>;
}

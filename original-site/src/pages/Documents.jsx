import {useEffect,useRef,useState} from 'react';
import {ShieldCheck} from 'lucide-react';
import {base44} from '@/api/base44Client';
import {useAuth} from '@/lib/AuthContext';
import PageHeader from '@/components/PageHeader';
import EmptyState from '@/components/EmptyState';
import CertificateDialog from '@/components/CertificateDialog';
import {formatDate,daysUntil} from '@/lib/format';
function PrivateNotes({user}){
 const [rows,setRows]=useState(null),[error,setError]=useState(false),[version,refresh]=useState(0);
 const [selected,select]=useState(''),[confirmation,setConfirmation]=useState(''),[busy,setBusy]=useState(false),[actionError,setActionError]=useState(''),[notice,setNotice]=useState('');
 const lock=useRef(false),mounted=useRef(true);
 useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
 async function remove(){
  if(lock.current||!selected||confirmation!=='SİL'||!rows?.some(x=>x.id===selected))return;
  lock.current=true;setBusy(true);setActionError('');setNotice('');
  try{
   await base44.functions.invoke('deletePrivateCertificateNote',{id:selected,userId:user.id,confirm:confirmation});
   if(mounted.current){select('');setConfirmation('');setNotice('Silme makbuzu doğrulandı.');setRows(null);refresh(v=>v+1);}
  }catch{if(mounted.current)setActionError('Silme doğrulanamadı; yeniden deneyebilirsiniz.');}
  finally{lock.current=false;if(mounted.current)setBusy(false);}
 }
 useEffect(()=>{
  let active=true;setRows(null);setError(false);
  base44.functions.invoke('myPrivateCertificateNotes',{userId:user.id}).then(({data})=>{if(active)setRows(data);}).catch(()=>{if(active)setError(true);});
  return()=>{active=false;};
 },[user.id,version]);
 return <div className="mx-auto w-full max-w-5xl space-y-5">
  <PageHeader title="Belgeler & İSG" description="Mesleki yeterlilik ve İSG eğitim notlarınızı takip edin."><CertificateDialog user={user} onSaved={()=>refresh(v=>v+1)}/></PageHeader>
  <p className="rounded border border-border p-3 text-sm">Özel notlar yalnız hesabınıza aittir. Dosya yükleme/indirme, sağlık belgesi ve resmî doğrulama henüz etkin değil. Bu kayıtlar saha uygunluğu kanıtı değildir.</p>
  <button type="button" className="rounded border border-border px-3 py-2 text-sm" disabled={busy} onClick={()=>{select('');setConfirmation('');setActionError('');setNotice('');refresh(v=>v+1);}}>Notları yenile</button>
  {actionError&&<p role="alert">{actionError}</p>}{notice&&<p role="status">{notice}</p>}
  {error?<p role="alert">Belge notları yüklenemedi.</p>:rows===null?<p role="status">Belge notları yükleniyor…</p>:rows.length===0?<EmptyState icon={ShieldCheck} title="Özel belge notu yok" description="Mesleki yeterlilik veya İSG eğitimi için not ekleyebilirsiniz."/>:rows.map(x=>{
   const days=daysUntil(x.valid_until);
   return <div key={x.id} className="rounded-xl border border-border bg-card p-4">
    <p className="break-words font-semibold">{x.name}</p>
    <p className="text-sm">{x.type==='isg'?'İSG eğitimi':'Mesleki yeterlilik'} · {x.issuer||'Kurum belirtilmedi'} · {formatDate(x.valid_until)}</p>
    {days!==null&&days<=60&&<p className="text-sm">{days<0?'Beyan edilen süre doldu':days+' gün kaldı'}</p>}
    <p className="text-xs text-muted-foreground">Kişisel not — doğrulanmadı</p>
    <button type="button" className="mt-2 rounded border border-border px-3 py-2 text-sm" disabled={busy} onClick={()=>{select(x.id);setConfirmation('');setActionError('');}}>Notu sil</button>
    {selected===x.id&&<div className="mt-2 space-y-2"><p className="text-sm">Not uygulama veritabanından kaldırılır. İçeriksiz işlem kaydı korunur; yedeklerin fiziksel silinmesi kapsamında değildir.</p><label className="block text-sm">Onay için SİL yazın<input className="block w-full rounded border border-border bg-card p-2" value={confirmation} disabled={busy} onChange={e=>setConfirmation(e.target.value)}/></label><button type="button" disabled={busy||confirmation!=='SİL'} onClick={remove} className="rounded border border-border px-3 py-2 text-sm">Silmeyi onayla</button><button type="button" disabled={busy} onClick={()=>{select('');setConfirmation('');}}>Vazgeç</button></div>}
   </div>;
  })}
 </div>;
}
export default function Documents(){const {user}=useAuth()||{};return user?.id?<PrivateNotes key={user.id} user={user}/>:null;}

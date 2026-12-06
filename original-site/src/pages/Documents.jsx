import {useEffect,useState} from 'react';
import {ShieldCheck} from 'lucide-react';
import {base44} from '@/api/base44Client';
import {useAuth} from '@/lib/AuthContext';
import PageHeader from '@/components/PageHeader';
import EmptyState from '@/components/EmptyState';
import CertificateDialog from '@/components/CertificateDialog';
import {formatDate,daysUntil} from '@/lib/format';
function PrivateNotes({user}){
 const [rows,setRows]=useState(null),[error,setError]=useState(false),[version,refresh]=useState(0);
 useEffect(()=>{
  let active=true;setRows(null);setError(false);
  base44.functions.invoke('myPrivateCertificateNotes',{userId:user.id}).then(({data})=>{if(active)setRows(data);}).catch(()=>{if(active)setError(true);});
  return()=>{active=false;};
 },[user.id,version]);
 return <div className="mx-auto w-full max-w-5xl space-y-5">
  <PageHeader title="Belgeler & İSG" description="Mesleki yeterlilik ve İSG eğitim notlarınızı takip edin."><CertificateDialog user={user} onSaved={()=>refresh(v=>v+1)}/></PageHeader>
  <p className="rounded border border-border p-3 text-sm">Özel notlar yalnız hesabınıza aittir. Dosya yükleme/indirme, sağlık belgesi ve resmî doğrulama henüz etkin değil. Bu kayıtlar saha uygunluğu kanıtı değildir.</p>
  <button type="button" className="rounded border border-border px-3 py-2 text-sm" onClick={()=>refresh(v=>v+1)}>Notları yenile</button>
  {error?<p role="alert">Belge notları yüklenemedi.</p>:rows===null?<p role="status">Belge notları yükleniyor…</p>:rows.length===0?<EmptyState icon={ShieldCheck} title="Özel belge notu yok" description="Mesleki yeterlilik veya İSG eğitimi için not ekleyebilirsiniz."/>:rows.map(x=>{
   const days=daysUntil(x.valid_until);
   return <div key={x.id} className="rounded-xl border border-border bg-card p-4">
    <p className="break-words font-semibold">{x.name}</p>
    <p className="text-sm">{x.type==='isg'?'İSG eğitimi':'Mesleki yeterlilik'} · {x.issuer||'Kurum belirtilmedi'} · {formatDate(x.valid_until)}</p>
    {days!==null&&days<=60&&<p className="text-sm">{days<0?'Beyan edilen süre doldu':days+' gün kaldı'}</p>}
    <p className="text-xs text-muted-foreground">Kişisel not — doğrulanmadı</p>
   </div>;
  })}
 </div>;
}
export default function Documents(){const {user}=useAuth()||{};return user?.id?<PrivateNotes key={user.id} user={user}/>:null;}

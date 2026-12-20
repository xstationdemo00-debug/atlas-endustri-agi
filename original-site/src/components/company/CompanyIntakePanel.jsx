import { useEffect, useState } from 'react';
import { base44 } from '@/api/base44Client';
import { docLabel } from '@/lib/companyVerification';
import { loadCompanyIntake, submitCompanyIntake, verificationProfileComplete } from '@/lib/companyIntake';

const labels={ready:'Kanıt kaydı hazır (onay değil)',rejected:'Reddedilmiş',withdrawn:'Geri çekilmiş',missing:'Kanıt kaydı yok'};
export default function CompanyIntakePanel({company,userId}){
 const companyId=company.id;
 const [intake,setIntake]=useState(null);
 const [state,setState]=useState('loading');
 const [revision,setRevision]=useState(0);
 const [busy,setBusy]=useState(false);
 const [message,setMessage]=useState('');
 const [error,setError]=useState('');
 useEffect(()=>{
  let current=true;
  setIntake(null);setState('loading');
  loadCompanyIntake((name,args)=>base44.functions.invoke(name,{...args,userId}),companyId)
   .then(value=>{if(current){setIntake(value);setState('ready');}})
   .catch(()=>{if(current){setIntake(null);setState('error');}});
  return ()=>{current=false;};
 },[companyId,userId,revision]);
 function refresh(){setIntake(null);setState('loading');setRevision(n=>n+1);}
 async function submit(){
  if(busy||state!=='ready'||intake?.intake_status!=='no_open_intake'||!verificationProfileComplete(company)||company.verification_status==='verified')return;
  setBusy(true);setError('');setMessage('');
  try{
   const result=await submitCompanyIntake((name,args)=>base44.functions.invoke(name,{...args,userId}),companyId);
   if(!result.ok){
    setError(result.missing_documents.length?'Sunucuda eksik kanıtlar: '+result.missing_documents.map(docLabel).join(', ')+'.':'Başvuru koşulları sunucuda sağlanmadı.');
    return;
   }
   setMessage('Sunucu başvuru kaydını doğruladı. Takip numarası: '+result.id);
   refresh();
  }catch{setError('Başvuru sonucu doğrulanamadı. Tekrar göndermeden önce durumu yenileyin.');refresh();}
  finally{setBusy(false);}
 }
 return <section className="space-y-3">
  <button type="button" disabled={busy||state==='loading'} onClick={refresh} className="rounded-lg border border-border px-3 py-2 text-sm disabled:opacity-50">Başvuru durumunu yenile</button>
  {state==='loading'?<p role="status" className="text-sm">Başvuru durumu yükleniyor...</p>
   :state==='error'?<p role="alert" className="text-sm text-destructive">Başvuru durumu alınamadı.</p>
   :intake?.intake_status==='submitted'?<div className="space-y-2 rounded-lg border border-border p-3">
    <p className="font-bold text-sm">Açık başvuru kaydı</p>
    <p className="break-all text-xs">Takip numarası: {intake.receipt_id}</p>
    <p className="text-xs">{new Date(intake.submitted_at).toLocaleString('tr-TR')}</p>
    {intake.evidence.map(item=><p key={item.type} className="text-sm">{docLabel(item.type)} · {labels[item.state]}</p>)}
    <p className="text-xs text-muted-foreground">Başvuru firma onayı veya yayın izni değildir.</p>
   </div>:<div className="space-y-2">
    {intake?.correction_documents?.length
     ?<p role="status" className="rounded-lg bg-amber-50 p-3 text-sm text-amber-950">
        Son başvurunuz iade edildi. Yeniden başvurmadan önce şu belgeleri kontrol edin ve eksikleri tamamlayın. {intake.correction_documents.map(docLabel).join(', ')}
      </p>
     :<p className="text-sm">Sunucuda açık başvuru kaydı yok.</p>}
    <p className="text-xs text-muted-foreground">Karantinadaki yüklemeler başvuru kanıtı değildir. Zorunlu belge kanıtı ve firma bilgilerini sunucu kontrol eder.</p>
    {company.verification_status==='verified'?<p className="text-sm">Firma profilinde doğrulanmış durum kayıtlı; yeni başvuru gönderilmez.</p>
    :<button type="button" disabled={busy||!verificationProfileComplete(company)} onClick={submit} className="rounded-lg bg-accent px-4 py-2 text-sm font-bold text-accent-foreground disabled:opacity-50">Doğrulama başvurusunu gönder</button>}
    {!verificationProfileComplete(company)&&<p className="text-xs text-muted-foreground">Önce zorunlu firma bilgileri ve üretim kabiliyetini kaydedin.</p>}
   </div>}
  {message&&<p role="status" className="break-all text-sm">{message}</p>}
  {error&&<p role="alert" className="text-sm text-destructive">{error}</p>}
 </section>;
}

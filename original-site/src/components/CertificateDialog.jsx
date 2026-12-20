import {useRef,useState} from 'react';
import {base44} from '@/api/base44Client';
import {Button} from '@/components/ui/button';
import {Dialog,DialogContent,DialogHeader,DialogTitle,DialogTrigger} from '@/components/ui/dialog';
import {Input} from '@/components/ui/input';
const initial={type:'mesleki',name:'',issuer:'',valid_until:''};
export default function CertificateDialog({user,onSaved}){
 const [open,setOpen]=useState(false),[form,setForm]=useState(initial),[busy,setBusy]=useState(false),[error,setError]=useState('');
 const pending=useRef(null),lock=useRef(false);
 const set=(key,value)=>{setForm(f=>({...f,[key]:value}));setError('');};
 async function submit(e){
  e.preventDefault();if(lock.current||!user?.id)return;
  lock.current=true;setBusy(true);setError('');
  try{
   const key=JSON.stringify(form);
   if(pending.current?.key!==key)pending.current={key,id:crypto.randomUUID()};
   await base44.functions.invoke('createPrivateCertificateNote',{userId:user.id,requestId:pending.current.id,form});
   pending.current=null;setForm(initial);setOpen(false);onSaved?.();
  }catch{setError('Belge notu kaydı doğrulanamadı.');}
  finally{lock.current=false;setBusy(false);}
 }
 return <Dialog open={open} onOpenChange={v=>{if(!busy)setOpen(v);}}>
  <DialogTrigger asChild><Button size="sm">Belge notu ekle</Button></DialogTrigger>
  <DialogContent className="max-h-[90vh] overflow-y-auto">
   <DialogHeader><DialogTitle>Özel mesleki belge notu</DialogTitle></DialogHeader>
   <p className="text-sm">Yalnız belge adı, kurum ve geçerlilik tarihi. Dosya, belge numarası, sağlık bilgisi ve kimlik bilgisi girmeyin. Bu not belge doğrulaması değildir.</p>
   <form onSubmit={submit} className="space-y-3">
    <label className="block text-sm">Tür<select className="block w-full rounded border border-border bg-card p-2" value={form.type} disabled={busy} onChange={e=>set('type',e.target.value)}><option value="mesleki">Mesleki yeterlilik</option><option value="isg">İSG eğitimi</option></select></label>
    <label className="block text-sm">Belge adı<Input required maxLength={120} value={form.name} disabled={busy} onChange={e=>set('name',e.target.value)}/></label>
    <label className="block text-sm">Veren kurum<Input maxLength={120} value={form.issuer} disabled={busy} onChange={e=>set('issuer',e.target.value)}/></label>
    <label className="block text-sm">Geçerlilik bitişi<Input type="date" min="1900-01-01" max="2100-12-31" value={form.valid_until} disabled={busy} onChange={e=>set('valid_until',e.target.value)}/></label>
    {error&&<p role="alert" className="text-sm text-destructive">{error}</p>}
    <Button type="submit" disabled={busy}>{busy?'Kaydediliyor…':'Özel notu kaydet'}</Button>
   </form>
  </DialogContent>
 </Dialog>;
}

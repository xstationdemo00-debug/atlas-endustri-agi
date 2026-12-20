import { useEffect, useRef, useState } from 'react';
import { base44 } from '@/api/base44Client';
import { useAuth } from '@/lib/AuthContext';
import { loadVerificationQueue } from '@/lib/verificationQueue';
import PageHeader from '@/components/PageHeader';
import EmptyState from '@/components/EmptyState';
import { ShieldAlert } from 'lucide-react';
import AdminQuarantinePanel from '@/components/company/AdminQuarantinePanel';

const documentLabels = { vergi_levhasi: 'Vergi levhası', ticaret_sicil: 'Ticaret sicili', imza_sirkuleri: 'İmza sirküleri' };
const stateLabels = { ready: 'Kayıt hazır (onay değil)', rejected: 'Reddedilmiş', withdrawn: 'Geri çekilmiş', missing: 'Kayıt bulunamadı' };

function AdminVerificationQueue({userId}) {
  const lock=useRef(false);
  const [busy,setBusy]=useState(false);
  const [confirmation,setConfirmation]=useState('');
  const [notice,setNotice]=useState('');
  const [queue, setQueue] = useState([]);
  const [selectedId, setSelectedId] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [revision, setRevision] = useState(0);

  useEffect(() => {
    let current = true;
    setLoading(true);
    setError(false);
    setQueue([]);
    loadVerificationQueue((name,args)=>base44.functions.invoke(name,{...args,userId}))
      .then(items=>{
        if(!current)return;
        setQueue(items);
        setSelectedId(prev=>items.some(item=>item.id===prev)?prev:(items[0]?.id||''));
      })
      .catch(()=>{if(current){setQueue([]);setSelectedId('');setError(true);}})
      .finally(()=>{if(current)setLoading(false);});
    return ()=>{current=false;};
  }, [revision,userId]);

  const selected = queue.find(item=>item.id===selectedId);
  async function sendBack(){
    if(lock.current||!selected||confirmation!==selected.id||!selected.evidence.some(e=>e.state!=='ready'))return;
    lock.current=true;
    setBusy(true);
    setNotice('');
    try{
      await base44.functions.invoke('returnIncompleteVerification',{
        id:selected.id,company_id:selected.company_id,userId,confirm:true
      });
      setNotice('Başvuru eksik belgelerin tamamlanması için firmaya iade edildi.');
    }catch{
      setNotice('İade doğrulanamadı. Güncel başvuru listesini kontrol edin.');
    }finally{
      lock.current=false;
      setBusy(false);
      refresh();
    }
  }
  const refresh = () => { setConfirmation(''); setQueue([]); setError(false); setLoading(true); setRevision(value=>value+1); };

  return (
    <div className="mx-auto w-full max-w-7xl space-y-5">
      <PageHeader title="Firma doğrulama masası" description="Yetkili başvuru kuyruğu ve zorunlu belge kayıt durumları." />
      <AdminQuarantinePanel userId={userId} />
      <p className="rounded-xl border border-border bg-card p-4 text-sm text-muted-foreground">
        Eksik belgeli başvuruları düzeltme için iade edebilirsiniz. Özel dosya görüntüleme, belge onayı ve firma doğrulama işlemleri henüz etkin değildir.
      </p>
      {notice&&<p role="status" className="text-sm">{notice}</p>}
      <button type="button" onClick={refresh} disabled={loading||busy} className="rounded-lg border border-border px-4 py-2 text-sm font-bold disabled:opacity-50">Yenile</button>
      {loading ? (
        <p role="status" className="py-10 text-center text-sm text-muted-foreground">Doğrulama kuyruğu yükleniyor...</p>
      ) : error ? (
        <p role="alert" className="rounded-xl border border-destructive p-4 text-sm text-destructive">Başvuru kuyruğu alınamadı. Yetkinizi ve bağlantıyı kontrol edip yeniden deneyin.</p>
      ) : queue.length===0 ? (
        <EmptyState icon={ShieldAlert} title="Bekleyen başvuru yok" description="Yetkili sunucu sorgusu açık başvuru döndürmedi." />
      ) : (
        <>
          <p className="text-sm text-muted-foreground">Gösterilen açık başvuru: {queue.length} (en fazla 50)</p>
          <div className="grid gap-4 lg:grid-cols-[320px_1fr]">
            <div className="min-w-0 space-y-2">
              {queue.map(item=>(
                <button type="button" key={item.id} disabled={busy} onClick={()=>{setConfirmation('');setNotice('');setSelectedId(item.id);}} aria-pressed={item.id===selectedId}
                  className={`w-full rounded-xl border p-3 text-left ${item.id===selectedId?'border-accent bg-accent/5':'border-border bg-card'}`}>
                  <p className="break-words text-sm font-bold">{item.company_name||'Firma adı belirtilmemiş'}</p>
                  <p className="text-xs text-muted-foreground">{item.city||'Şehir belirtilmemiş'}</p>
                </button>
              ))}
            </div>
            {selected&&(
              <section className="min-w-0 rounded-xl border border-border bg-card p-4 sm:p-5">
                <h2 className="break-words text-base font-bold">{selected.company_name||'Firma'}</h2>
                <p className="mt-2 break-all text-xs text-muted-foreground">Başvuru: {selected.id}</p>
                <p className="mt-1 text-xs text-muted-foreground">{new Date(selected.submitted_at).toLocaleString('tr-TR')}</p>
                <div className="mt-4 space-y-2">
                  {selected.evidence.map(entry=>(
                    <div key={entry.type} className="flex flex-wrap justify-between gap-2 rounded-lg border border-border p-3 text-sm">
                      <span>{documentLabels[entry.type]}</span>
                      <span className="text-muted-foreground">{stateLabels[entry.state]}</span>
                    </div>
                  ))}
                </div>
                {selected.evidence.some(e=>e.state!=='ready')&&
                  <fieldset className="mt-5 space-y-3 border-t pt-4" disabled={busy}>
                    <label className="flex items-start gap-2 text-sm">
                      <input type="checkbox" checked={confirmation===selected.id}
                        onChange={e=>setConfirmation(e.target.checked?selected.id:'')} />
                      Eksik belgeleri kontrol ettim. Başvurunun kapatılıp firmaya iade edilmesini onaylıyorum.
                    </label>
                    <button type="button" disabled={confirmation!==selected.id} onClick={sendBack}
                      className="rounded-lg border border-amber-700 px-4 py-2 text-sm font-bold disabled:opacity-50">
                      Düzeltme için iade et
                    </button>
                  </fieldset>}
              </section>
            )}
          </div>
        </>
      )}
    </div>
  );
}

export default function CompanyVerification() {
  const {user,isLoadingAuth}=useAuth()||{};
  if(isLoadingAuth)return <p role="status" className="p-4 text-sm">Oturum doğrulanıyor...</p>;
  if(!user?.id||user.role!=='admin')return (
    <div className="mx-auto w-full max-w-3xl">
      <EmptyState icon={ShieldAlert} title="Yönetici yetkisi gerekli" description="Firma doğrulama masası yalnızca kurumsal yöneticiler tarafından kullanılır." />
    </div>
  );
  return <AdminVerificationQueue key={user.id} userId={user.id} />;
}

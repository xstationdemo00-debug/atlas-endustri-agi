import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import SecurityAuditPanel from '@/components/security/SecurityAuditPanel';
import EncryptedTenderBackupPanel from '@/components/security/EncryptedTenderBackupPanel';
import { Fingerprint, ShieldAlert, ShieldCheck, Smartphone, MailCheck, DatabaseBackup } from 'lucide-react';
import { getCaptchaConfig } from '@/lib/captchaConfig';

const NOTES=[
  ['Giriş ve e-posta kodu','Kayıt ekranı Neon Auth e-posta doğrulama kodunu kullanır.'],
  ['Sunucu kimlik kontrolü','Girişli güvenli talep akışı doğrulanmış üyelik ister.'],
  ['Veri yetkileri','Bağımsız Neon Veri API’sine aktarılan kayıtlarda PostgreSQL satır düzeyi erişim kuralları uygulanır.'],
  ['Yönetim yetkileri','Yönetim işlemlerinin yetkisi ilgili sunucu işlevinde denetlenir.'],
  ['Başvuru sınırları','Güvenli talep akışında günlük başvuru sınırı uygulanır.'],
];
export default function SecurityCenter(){
  const [captcha,setCaptcha]=useState(null);
  const [error,setError]=useState(false);
  useEffect(()=>{
    let active=true;
    getCaptchaConfig()
      .then(d=>{if(active)setCaptcha(d.enabled===true);})
      .catch(()=>{if(active)setError(true);});
    return ()=>{active=false;};
  },[]);
  return (
    <div className="mx-auto max-w-5xl space-y-5">
      <header>
        <p className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-amber-700">
          <ShieldCheck size={16}/> Atlas Endüstri Ağı · Yönetici
        </p>
        <h1 className="mt-2 text-2xl font-black">Çok Katmanlı Güvenlik Merkezi</h1>
        <p className="mt-2 text-sm leading-6 text-muted-foreground">
          Güvenlik kontrollerinin ve bekleyen kurulumların durumunu izle. Hiçbir sistem sıfır saldırı riski garantisi vermez.
        </p>
      </header>
      <section className="grid gap-3 md:grid-cols-2">
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-5">
          <h2 className="flex items-center gap-2 text-sm font-extrabold text-emerald-950"><MailCheck size={18}/> E-posta doğrulaması</h2>
          <p className="mt-2 text-xs leading-6 text-emerald-950">
            Neon Auth kayıt akışında tek kullanımlık e-posta kodu bulunur. Girişli güvenli talep akışı doğrulanmış üyelik gerektirir.
          </p>
        </div>
        <div className="rounded-xl border border-amber-200 bg-amber-50 p-5">
          <h2 className="flex items-center gap-2 text-sm font-extrabold text-amber-950"><Smartphone size={18}/> Yönetici çok faktörlü doğrulaması</h2>
          <p className="mt-2 text-xs leading-6 text-amber-950">
            Bu ekrandan Neon Auth hesabının MFA durumu doğrulanamıyor. Yönetici MFA kurulum ve yönetim akışı bu arayüze bağlı değil.
          </p>
        </div>
        <div className="rounded-xl border border-border bg-card p-5">
          <h2 className="flex items-center gap-2 text-sm font-extrabold"><Fingerprint size={18}/> Cloudflare Turnstile CAPTCHA</h2>
          <p className="mt-2 text-xs leading-6 text-muted-foreground" role={error ? 'alert' : 'status'}>
            {error?'CAPTCHA durumu alınamadı.':
             captcha===true?'Bağımsız API, Turnstile doğrulamasını etkin olarak bildiriyor.':
             captcha===false?'Bağımsız API, Turnstile doğrulamasını kapalı olarak bildiriyor.':
             'CAPTCHA durumu kontrol ediliyor…'}
          </p>
          <p className="mt-2 text-[11px] leading-5 text-muted-foreground">
            Durum, bağımsız Atlas API’sinin herkese açık yapılandırma yanıtından alınır.
          </p>
        </div>
        <div className="rounded-xl border border-border bg-card p-5">
          <h2 className="flex items-center gap-2 text-sm font-extrabold"><DatabaseBackup size={18}/> Yedek, olay kaydı ve geri yükleme</h2>
          <p className="mt-2 text-xs leading-6 text-muted-foreground">
            Teknik ihale araçları hesaba açık kayıtları dışa aktarır ve şifreli dosyaları tarayıcıda doğrular.
            Otomatik tam veri yedeği, veritabanı geri yükleme tatbikatı, değiştirilemez denetim günlüğü
            ve güvenlik olayı uyarıları henüz tamamlanmadı.
          </p>
        </div>
      </section>
      <section className="rounded-xl border border-border bg-card p-5">
        <h2 className="text-base font-extrabold">Etkin koruma katmanları</h2>
        <div className="mt-3 grid gap-3 md:grid-cols-2">
          {NOTES.map(([title,description])=>(
            <div key={title} className="flex items-start gap-2 rounded-lg border border-border bg-background p-3">
              <ShieldCheck size={16} className="mt-0.5 shrink-0 text-emerald-700"/>
              <div><p className="text-sm font-bold">{title}</p><p className="mt-1 text-xs leading-5 text-muted-foreground">{description}</p></div>
            </div>
          ))}
        </div>
      </section>
      <SecurityAuditPanel />
      <EncryptedTenderBackupPanel />
      <section className="rounded-xl border border-amber-200 bg-amber-50 p-5">
        <h2 className="flex items-center gap-2 font-bold text-amber-950"><ShieldAlert size={17}/> Lansman öncesinde zorunlu kontroller</h2>
        <ul className="mt-2 list-disc space-y-1 pl-5 text-xs leading-6 text-amber-950">
          <li>Neon Auth yönetici MFA akışının yapılandırılması ve doğrulanması.</li>
          <li>Turnstile etkinleştirildiğinde sunucu doğrulamasının test edilmesi.</li>
          <li>Normal kullanıcıyla yönetici ekranı, API, veri okuma-yazma ve dosya erişim testleri.</li>
          <li>Veritabanı yedeğinin ayrı ortamda saklanması; geri yükleme tatbikatı ve olay izleme.</li>
          <li>Güncel paket güvenlik taraması, kimlik/veri saklama süreleri ve KVKK kontrolleri.</li>
        </ul>
      </section>
      <div className="flex flex-wrap gap-2">
        <Link to="/yonetim" className="rounded-lg border border-border bg-card px-3 py-2 text-xs font-bold">Kurumsal yönetim</Link>
        <Link to="/guvenli-talep" className="rounded-lg border border-border bg-card px-3 py-2 text-xs font-bold">Doğrulanmış başvuru formu</Link>
      </div>
    </div>
  );
}

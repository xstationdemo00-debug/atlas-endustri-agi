import { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { ArrowRight, SearchCheck, CheckCircle2, ClipboardList, Factory, Mail, ShieldAlert, Wrench, Globe2, Handshake, BookOpenCheck } from 'lucide-react';
import { PUBLIC_RECIPIENT, submitPublicInquiry } from '@/lib/publicInquiry';

const SERVICES = [
  { id:'supplier_research', name:'Tedarikçi araştırması', detail:'Teknik şartlara uygun, doğrulama sürecinden geçirilecek endüstriyel tedarikçi adaylarını araştırma ve karşılaştırma.' },
  { id:'subcontractor_research', name:'Alt yüklenici araştırması', detail:'İmalat, kaynak, montaj ve bakım iş paketlerinde ticari alt yüklenici adaylarını belirleme.' },
  { id:'procurement_scope', name:'Teknik talep ve teklif dosyası', detail:'İş kapsamını, teknik gereklilikleri, termin ve teklif karşılaştırma kriterlerini birlikte yapılandırma.' },
  { id:'turkey_partnership', name:'Türkiye iş ortaklığı araştırması', detail:'Türkiye genelinde üretici, fason imalatçı, distribütör, tedarikçi ve proje ortağı adaylarını keşfetme.' },
  { id:'crossborder_partnership', name:'Uluslararası iş ortaklığı ön araştırması', detail:'İhracat, ithalat ve sınır ötesi proje işbirliklerinde muhtemel ticari ortakları ve ön yeterlilik koşullarını araştırma. İlk aşamada danışmanlık ön çalışmasıdır.' },
  { id:'project_lifecycle', name:'Proje süreci ve çoklu çözüm analizi', detail:'Fırsat keşfi, şartname analizi, çözüm ortakları, teklif, iş planı, saha koordinasyonu ve teslim için aşamalı yönetim desteği.' },
  { id:'team_need_analysis', name:'Usta / ekip ihtiyacı ön analizi', detail:'Projenin ihtiyaç duyduğu meslek, belge, ekip büyüklüğü ve iş planının değerlendirilmesi. İşe yerleştirme veya işçi temini değildir.' }
];
const INITIAL = { company:'', contact:'', email:'', phone:'', city:'', service:'project_lifecycle', description:'' };
const MAIL = PUBLIC_RECIPIENT;
const OFFER_SUBJECT = 'Atlas Endüstri Ağı | Hizmet teklif talebi';

function tenderDescription(search) {
  const reference = new URLSearchParams(search).get('ikn') || '';
  return /^\d{4}\/\d{4,8}$/.test(reference)
    ? 'EKAP ihale/proje kayıt numarası: '+reference+'. Bu fırsat için teknik gereklilik ve uygun ticari çözüm araştırması hakkında bilgi almak istiyorum.'
    : '';
}

function focusOffer(section, behavior) {
  section.focus({preventScroll:true});
  section.scrollIntoView({behavior,block:'start'});
}

export default function CommercialServices() {
  const { hash, key, search } = useLocation();
  const offerRef = useRef(null);
  const [form,setForm] = useState(()=>({...INITIAL, description:tenderDescription(search)}));
  useEffect(()=>{
    const description = tenderDescription(search);
    if (description) setForm(prev=>({...prev,service:INITIAL.service,description}));
  },[search]);
  useEffect(()=>{
    if (hash === '#teklif') focusOffer(offerRef.current, 'auto');
  },[hash,key]);
  const [sentToClient,setSentToClient] = useState(false);
  const [consent,setConsent] = useState(false);
  const [honey,setHoney] = useState('');
  const [saving,setSaving] = useState(false);
  const [error,setError] = useState('');
  const [notice,setNotice] = useState('');
  const [savedId,setSavedId] = useState('');
  function setValue(key,value) {setForm(prev=>({...prev,[key]:value}));}
  function scrollToOffer() { focusOffer(offerRef.current, 'smooth'); }
  function requestService(serviceId) {setValue('service',serviceId);scrollToOffer();}
  function requestEfficiencyPilot() {
    setForm(prev=>({...prev,
      service:'project_lifecycle',
      description:'Operasyonel verimlilik pilotu hakkında görüşmek istiyoruz. İşimizin kapsamı, planlanan süre, ekip ve maliyet kayıpları için ön değerlendirme talep ediyoruz.'
    }));
    scrollToOffer();
  }
  const mailto = 'mailto:'+MAIL+'?subject='+encodeURIComponent(OFFER_SUBJECT)+'&body='+encodeURIComponent([
    'ATLAS ENDÜSTRİ AĞI — HİZMET TEKLİF TALEBİ',
    '',
    'Firma / işletme adı: '+form.company,
    'İlgili kişi: '+form.contact,
    'İş e-postası: '+form.email,
    'Telefon: '+form.phone,
    'Şehir: '+form.city,
    'Hizmet: '+(SERVICES.find(service=>service.id===form.service)?.name||form.service),
    '',
    form.description,
    '',
    'Bu e-posta ücretli sipariş, satın alma taahhüdü veya ödeme talimatı değildir.'
  ].join('\n'));
  async function submit(event) {
    event.preventDefault();
    setError('');
    setNotice('');
    setSentToClient(false);
    setSaving(true);
    try {
      const service = SERVICES.find(item=>item.id===form.service);
      const data = await submitPublicInquiry({
        company: form.company,
        contact: form.contact,
        email: form.email,
        phone: form.phone,
        city: form.city,
        service: form.service,
        serviceName: service?.name || '',
        description: form.description,
        consent,
        website: honey
      },{
        onStatus: status => setNotice(status==='waking'
          ? 'Atlas veri sunucusu başlatılıyor; otomatik yeniden kontrol ediyoruz…'
          : status==='saving' ? 'Talebiniz Atlas veritabanına kaydediliyor…'
          : 'Atlas veri sunucusu kontrol ediliyor, gerekiyorsa uyanmasını bekliyoruz…')
      });
      setSavedId(data.reference || '');
      setSentToClient(true);
      setNotice('');
      setForm({...INITIAL});
      setConsent(false);
      setHoney('');
    } catch(e) {
      setNotice('');
      setError((e instanceof Error ? e.message : 'Talep gönderilemedi.') + ' Alternatif olarak e-posta bağlantısını kullanabilirsiniz.');
    } finally {setSaving(false);}
  }

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <header className="bg-slate-950 text-white">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-4 px-4 py-4 sm:px-8">
          <div className="flex items-center gap-3"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-amber-500 font-black text-slate-950">A</span><div><p className="text-sm font-extrabold tracking-wider">ATLAS ENDÜSTRİ AĞI</p><p className="text-xs text-slate-300">Proje · Tedarik · İşbirliği</p></div></div>
          <Link className="rounded-lg border border-white/30 px-3 py-2 text-xs font-semibold hover:bg-white/10" to="/login">Platforma giriş</Link>
        </div>
      </header>
      <main>
        <section className="bg-slate-950 px-4 pb-14 pt-12 text-white sm:px-8">
          <div className="mx-auto max-w-6xl">
            <span className="rounded-full border border-amber-500/50 bg-amber-500/10 px-3 py-1 text-xs font-semibold text-amber-300">Türkiye'den dünyaya · B2B sanayi işbirliği pilotu</span>
            <h1 className="mt-6 max-w-3xl text-3xl font-black leading-tight tracking-tight sm:text-5xl">Sanayide yeni iş bağlantıları kurmanın daha akıllı yolu.</h1>
            <p className="mt-5 max-w-2xl text-base leading-relaxed text-slate-300">Atlas Endüstri Ağı; üreticileri, yüklenicileri ve tedarikçileri yurt içi ve uluslararası iş fırsatları etrafında buluşturmayı hedefleyen bir B2B girişimidir. Başlangıçta Türkiye genelinde proje, tedarikçi ve ticari alt yüklenici araştırması hizmetleri için talep topluyoruz; uluslararası eşleştirme hizmetlerimizi kademeli olarak geliştireceğiz.</p>
            <div className="mt-5 rounded-xl border border-amber-400/40 bg-amber-500/10 p-4 text-sm text-amber-100"><div className="flex flex-wrap items-center justify-between gap-3"><p className="font-bold">Sanayi firmaları için seçilmiş ihale ve proje fırsatları yayında.</p><Link to="/ihaleler" className="inline-flex items-center gap-2 rounded-lg bg-amber-500 px-4 py-2 text-xs font-extrabold text-slate-950">İhaleleri incele <SearchCheck size={16}/></Link></div><p className="mt-2 text-xs leading-5 text-slate-300">İlanları sektör, şehir ve ihale tarihine göre araştırın. Katılım ve güncel durum için resmî kaynağı kontrol edin.</p></div>
            <div className="mt-4 flex flex-wrap items-center gap-2 text-xs font-semibold text-amber-100"><Link to="/cozumler" className="rounded-lg border border-amber-500/50 px-3 py-2 hover:bg-amber-500/10">Projeden teslime çoklu çözümlerimizi gör →</Link></div>
            <div className="mt-7 flex flex-wrap items-center gap-3"><button type="button" onClick={scrollToOffer} className="inline-flex items-center gap-2 rounded-lg bg-amber-500 px-5 py-3 text-sm font-extrabold text-slate-950 hover:bg-amber-400">Hizmet için teklif iste <ArrowRight size={17}/></button><Link to="/nasil-calisir" className="inline-flex items-center gap-2 rounded-lg border border-white/40 px-5 py-3 text-sm font-bold text-white hover:bg-white/10">Sistem nasıl çalışır? <BookOpenCheck size={16}/></Link><button type="button" onClick={()=>document.getElementById('pilot-paket')?.scrollIntoView({behavior:'smooth',block:'start'})} className="inline-flex items-center gap-2 rounded-lg border border-white/40 px-5 py-3 text-sm font-bold text-white hover:bg-white/10">Pilot paketini incele</button></div>
          </div>
        </section>
        <section className="mx-auto max-w-6xl px-4 py-12 sm:px-8">
          <div className="flex flex-wrap items-center justify-between gap-3"><h2 className="text-2xl font-bold">Kurumsal çözüm alanlarımız</h2><Link to="/register" className="rounded-lg border border-amber-500 px-4 py-2 text-sm font-bold text-amber-900 hover:bg-amber-50">Üretici / yüklenici olarak ağa katıl</Link></div>
          <p className="mt-2 text-sm text-slate-600">Hizmet kapsamı ve ücreti yazılı teklifle belirlenir. Bu sayfada kartla ödeme alınmaz.</p><p className="mt-2 text-xs text-slate-500">Kayıt sonrası üretim kabiliyetlerinizi, malzemeleri ve işbirliği tercihlerinizi firma profilinize girebilirsiniz. Firmalar doğrulanmadan ve paylaşım izni alınmadan anlaşmalı ortak olarak gösterilmez.</p>
          <div className="mt-6 grid gap-4 md:grid-cols-3">
            {SERVICES.map((service,index)=>{const Icon=[Factory,Wrench,ClipboardList,Handshake,Globe2,ClipboardList,Factory][index];return <div key={service.id} className="rounded-xl border border-slate-200 bg-white p-6 shadow-sm"><Icon className="text-amber-600" size={26}/><h3 className="mt-4 text-lg font-bold">{service.name}</h3><p className="mt-3 min-h-24 text-sm leading-relaxed text-slate-600">{service.detail}</p><p className="mt-5 border-t pt-4 text-sm font-semibold">Ücret: Kapsama göre yazılı teklif</p><button type="button" onClick={()=>requestService(service.id)} className="mt-4 inline-flex items-center gap-1 text-sm font-bold text-amber-700">Bu hizmet için talep bırak <ArrowRight size={15}/></button></div>})}
          </div>
        </section>
        <section id="verimlilik" className="border-y border-slate-200 bg-white px-4 py-12 sm:px-8">
          <div className="mx-auto max-w-6xl">
            <span className="inline-flex rounded-full bg-sky-50 px-3 py-1 text-xs font-extrabold text-sky-900">Yeni pilot yaklaşımı · Ölçülebilir operasyonel verimlilik</span>
            <h2 className="mt-3 max-w-3xl text-2xl font-black tracking-tight sm:text-3xl">
              Daha hızlı teslim, daha az kayıp zaman, adil çalışma.
            </h2>
            <p className="mt-4 max-w-4xl text-sm leading-7 text-slate-700">
              Atlas'ın hedefi çalışanı daha ucuza veya güvensiz biçimde çalıştırmak değildir.
              Teknik iş paketlerini doğru ekiplerle planlamak; malzeme beklemelerini, tekrar işçiliği
              ve hazırlıksız başlangıçları azaltmaktır. Süre ve maliyet faydası ancak aynı kapsam,
              kalite, güvenlik ve çalışan hakları korunarak belgelenirse gerçek tasarruf sayılır.
            </p>
            <div className="mt-6 grid gap-4 md:grid-cols-2">
              <article className="rounded-xl border border-slate-200 bg-slate-50 p-5">
                <h3 className="flex items-center gap-2 text-base font-extrabold"><Factory size={20} className="text-amber-600"/> Özel sanayi kuruluşları</h3>
                <p className="mt-2 text-sm leading-6 text-slate-700">
                  İş paketleri, doğru alt yüklenici araştırması, başlangıç maliyeti ve gerçekleşme
                  takibiyle sınırlı bir pilot uygulanabilir. Belgeli net verimlilik farkı oluşursa,
                  çalışanlara ek pay dahil paylaşım ancak önceden yazılı sözleşme ve gerekli incelemelerle değerlendirilir.
                </p>
                <p className="mt-2 text-xs font-semibold text-slate-600">
                  İlk ölçütler: ekip bekleme süresi, yeniden işçilik, teknik kabul, İSG ve toplam maliyet.
                </p>
              </article>
              <article className="rounded-xl border border-slate-200 bg-slate-50 p-5">
                <h3 className="flex items-center gap-2 text-base font-extrabold"><ClipboardList size={20} className="text-amber-600"/> Kamu kurumları ve kamu projeleri</h3>
                <p className="mt-2 text-sm leading-6 text-slate-700">
                  İhale ve teknik şartname maddelerini iş kalemlerine bağlayan, proje ilerleyişini
                  görünür kılan ve gecikme risklerini raporlayan karar destek yaklaşımı öneriyoruz.
                  Özel sektör tasarruf-paylaşım modeli kamu sözleşmelerine otomatik uygulanmaz.
                </p>
                <p className="mt-2 text-xs font-semibold text-slate-600">
                  İlk ölçütler: doküman izlenebilirliği, kapsam değişikliği, ilerleme ve kabul kayıtları.
                </p>
              </article>
            </div>
            <div className="mt-5 flex flex-wrap items-center gap-3">
              <button type="button" onClick={requestEfficiencyPilot} className="inline-flex items-center gap-2 rounded-lg bg-slate-950 px-5 py-3 text-sm font-extrabold text-white">
                Verimlilik pilotu için ön görüşme iste <ArrowRight size={16}/>
              </button>
              <p className="text-xs text-slate-600">Henüz performans garantisi, tasarruf taahhüdü veya otomatik bonus ödemesi sunulmaz.</p>
            </div>
          </div>
        </section>
        <section id="pilot-paket" className="border-y border-amber-200 bg-amber-50 px-4 py-12 sm:px-8">
          <div className="mx-auto grid max-w-6xl gap-6 lg:grid-cols-2">
            <div className="flex flex-col justify-center">
              <span className="inline-flex w-fit rounded-full bg-amber-200 px-3 py-1 text-xs font-extrabold text-amber-900">İlk müşteri pilot paketi</span>
              <h2 className="mt-4 text-2xl font-black tracking-tight sm:text-3xl">Tedarikçi Ön Araştırma Raporu</h2>
              <p className="mt-3 text-sm leading-7 text-slate-700">Tek bir iş kalemi için, seçilen bir Türkiye bölgesinde en çok 3 ticari tedarikçi veya fason imalatçı adayının açık kaynaklara dayalı ön araştırması.</p>
              <ul className="mt-5 space-y-2 text-sm text-slate-700">
                <li className="flex gap-2"><CheckCircle2 size={18} className="shrink-0 text-emerald-600"/> Firma adaylarının faaliyet alanı ve kamuya açık iletişim kanalları</li>
                <li className="flex gap-2"><CheckCircle2 size={18} className="shrink-0 text-emerald-600"/> Temel teknik uygunluk kontrol listesi ve varsa belirsizlikler</li>
                <li className="flex gap-2"><CheckCircle2 size={18} className="shrink-0 text-emerald-600"/> 2–4 sayfalık özet rapor, kaynak bağlantıları ve sonraki adım önerileri</li>
              </ul>
              <p className="mt-4 text-xs leading-5 text-slate-600">Bu hizmet, şirketlerin belgesel/yerinde denetimini, fiyat tekliflerini, kesin ürün teminini veya işçi yerleştirmesini içermez. Uygun aday bulunamaması halinde araştırma bulguları ve sınırlamalar raporlanır.</p>
            </div>
            <div className="rounded-2xl border border-amber-300 bg-white p-6 shadow-sm sm:p-8">
              <p className="text-xs font-bold uppercase tracking-widest text-amber-700">Pilot araştırma hizmeti · ön fiyat</p>
              <div className="mt-3 flex items-end gap-2"><span className="text-4xl font-black text-slate-950">2.900 TL</span><span className="pb-1 text-sm text-slate-500">başlangıç kapsamı</span></div>
              <p className="mt-3 text-sm leading-6 text-slate-700">Bir teknik iş kalemi, bir bölge, en fazla 3 aday firma. Teslim hedefi: iş kapsamı onayından itibaren 3 iş günü; kesin süre teklif aşamasında teyit edilir.</p>
              <p className="mt-3 text-xs leading-5 text-slate-500">Fiyat pilot önerisidir; vergisel koşullar, ek araştırma ihtiyaçları, sözleşme ve faturalama koşulları yazılı teklifte netleşir. Şu anda online ödeme alınmaz.</p>
              <button type="button" onClick={()=>requestService('supplier_research')} className="mt-6 flex w-full items-center justify-center gap-2 rounded-lg bg-slate-950 px-4 py-3 text-sm font-extrabold text-white hover:bg-slate-800">Bu paket için teklif iste <ArrowRight size={17}/></button>
              <div className="mt-4 grid grid-cols-3 gap-3 border-t border-slate-200 pt-4 text-center text-xs text-slate-600">
                <div><strong className="block text-base text-slate-900">1</strong> iş kalemi</div><div><strong className="block text-base text-slate-900">3'e kadar</strong> firma adayı</div><div><strong className="block text-base text-slate-900">3 iş günü</strong> hedef süre</div>
              </div>
            </div>
          </div>
        </section>
        <section className="border-t border-slate-200 bg-slate-100 px-4 py-12 sm:px-8">
          <div className="mx-auto max-w-6xl">
            <p className="text-xs font-bold uppercase tracking-wider text-amber-700">Türkiye + uluslararası pazarlar</p>
            <h2 className="mt-2 text-2xl font-black">İşbirliğini yalnızca bugünkü işler için değil, uzun vadeli büyüme için planlıyoruz.</h2>
            <p className="mt-3 max-w-3xl text-sm leading-7 text-slate-700">Atlas Endüstri Ağı'nın amacı sanayi kuruluşlarının üretim kapasitesini, proje ortaklıklarını ve tedarik ilişkilerini geliştirmek. Aşağıdaki başlıklar faaliyet alanı ve gelişim hedefleridir; mevcut sözleşmeli uluslararası iş ortaklarımız olduğu anlamına gelmez.</p>
            <div className="mt-6 grid gap-4 md:grid-cols-3">
              <div className="rounded-xl bg-white p-5 shadow-sm"><Factory className="text-amber-700"/><h3 className="mt-3 font-bold">Türkiye sanayi ağı</h3><p className="mt-2 text-sm leading-6 text-slate-600">OSB'ler, imalatçılar, ana yükleniciler ve tedarikçiler arasında yeni ticari bağlantıları araştırma; yerli üretim ve fason iş paketi olanaklarını görünür kılma.</p></div>
              <div className="rounded-xl bg-white p-5 shadow-sm"><Globe2 className="text-amber-700"/><h3 className="mt-3 font-bold">Sınır ötesi iş ortaklıkları</h3><p className="mt-2 text-sm leading-6 text-slate-600">Avrupa ve komşu pazarlarda uygun üretici, distribütör ve proje ortağı adaylarını tespit etme; teknik, ticari ve uygunluk koşullarını ön araştırma.</p></div>
              <div className="rounded-xl bg-white p-5 shadow-sm"><Handshake className="text-amber-700"/><h3 className="mt-3 font-bold">Sürekli gelişim ve işbirliği</h3><p className="mt-2 text-sm leading-6 text-slate-600">Uzun vadede mesleki eğitim kuruluşları, belgelendirme kurumları, lojistik sağlayıcılar ve sanayi ekosistemiyle ortak programlar geliştirme.</p></div>
            </div>
            <div className="mt-8 rounded-xl border border-slate-200 bg-white p-6">
              <h3 className="text-lg font-bold">3 aşamalı gelişim perspektifi</h3>
              <div className="mt-5 grid gap-5 md:grid-cols-3">
                <div><p className="text-xs font-bold uppercase text-amber-700">İlk 6 ay · Pilot</p><p className="mt-2 text-sm text-slate-700">Gerçek taleplerin doğrulanması, ücretli araştırma hizmetinin sınanması, firma ve tedarikçi veri kalitesi ile güvenlik altyapısının geliştirilmesi.</p></div>
                <div><p className="text-xs font-bold uppercase text-amber-700">6–18 ay · Türkiye ağı</p><p className="mt-2 text-sm text-slate-700">Talebe bağlı olarak yeni sanayi bölgeleri, ticari iş paketi eşleştirme, teklif karşılaştırma ve nitelikli alt yüklenici araştırması süreçlerinin genişletilmesi.</p></div>
                <div><p className="text-xs font-bold uppercase text-amber-700">18–36 ay · Sınır ötesi</p><p className="mt-2 text-sm text-slate-700">Mevzuat, finansman ve talep koşulları oluşursa uluslararası B2B partner araştırması, çok dilli hizmetler ve mesleki gelişim işbirlikleri için pilotlar.</p></div>
              </div>
              <p className="mt-4 border-t border-slate-200 pt-4 text-xs leading-6 text-slate-500">Zamanlar hedef niteliğindedir; kesin taahhüt, garanti edilmiş yurtdışı anlaşması veya gerçekleşmiş büyüme değildir.</p>
            </div>
            <p className="mt-5 text-sm font-semibold text-slate-800">International business inquiries: Supplier research, subcontractor discovery and cross-border industrial cooperation — initial market assessment available upon request.</p>
          </div>
        </section>
        <section ref={offerRef} id="teklif" tabIndex={-1} className="border-y border-slate-200 bg-white">
          <div className="mx-auto grid max-w-6xl gap-10 px-4 py-12 sm:px-8 lg:grid-cols-5">
            <div className="lg:col-span-2">
              <h2 className="text-2xl font-bold">Projeniz için teklif isteyin</h2>
              <p className="mt-3 text-sm leading-relaxed text-slate-600">İşinizin kapsamını paylaşın. Talebiniz doğrudan Atlas Endüstri Ağı sistemine kaydedilir. İlk görüşmede kapsamı ve hizmet bedelini netleştiririz.</p>
              <div className="mt-6 flex flex-col gap-3 text-sm">
                <div className="flex items-center gap-2"><CheckCircle2 size={18} className="text-emerald-600"/> Firma ihtiyacı ve teknik kapsam analizi</div>
                <div className="flex items-center gap-2"><CheckCircle2 size={18} className="text-emerald-600"/> Ticari tedarik seçeneklerinin araştırılması</div>
                <div className="flex items-center gap-2"><CheckCircle2 size={18} className="text-emerald-600"/> Yazılı hizmet ve fiyat teklifinin paylaşılması</div>
              </div>
              <p className="mt-6 flex items-center gap-2 text-sm"><Mail size={16}/> <a className="font-semibold underline" href={'mailto:'+MAIL}>{MAIL}</a></p>
            </div>
            <form className="space-y-4 rounded-xl border border-slate-200 bg-slate-50 p-5 lg:col-span-3" onSubmit={submit}>
              <label className="block text-sm font-semibold">Firma / işletme adı *<input required maxLength={120} value={form.company} onChange={e=>setValue('company',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="Firma adı"/></label>
              <div className="grid gap-4 sm:grid-cols-2">
                <label className="block text-sm font-semibold">İlgili kişi *<input required maxLength={120} value={form.contact} onChange={e=>setValue('contact',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="Ad soyad"/></label>
                <label className="block text-sm font-semibold">İş e-postası *<input required type="email" maxLength={180} value={form.email} onChange={e=>setValue('email',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="yetkili@firma.com"/></label>
                <label className="block text-sm font-semibold">Telefon<input maxLength={40} value={form.phone} onChange={e=>setValue('phone',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="İsteğe bağlı"/></label>
                <label className="block text-sm font-semibold">Şehir<input maxLength={80} value={form.city} onChange={e=>setValue('city',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="Örn. Ankara"/></label>
              </div>
              <label className="block text-sm font-semibold">Hizmet türü<select value={form.service} onChange={e=>setValue('service',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal">{SERVICES.map(s=><option value={s.id} key={s.id}>{s.name}</option>)}</select></label>
              <label className="block text-sm font-semibold">Proje / tedarik ihtiyacı *<textarea required minLength={20} maxLength={3000} rows={5} value={form.description} onChange={e=>setValue('description',e.target.value)} className="mt-1 block w-full rounded-md border border-slate-300 bg-white px-3 py-2 font-normal" placeholder="İş kalemi, lokasyon, iş programı ve aranan teknik yeterlilikleri yazın."/></label>
              <label className="absolute left-[-10000px]" aria-hidden="true" tabIndex={-1}>Website<input name="website_extra" type="text" autoComplete="off" tabIndex={-1} value={honey} onChange={e=>setHoney(e.target.value)}/></label>
              <label className="flex items-start gap-2 text-xs leading-relaxed text-slate-600"><input required type="checkbox" checked={consent} onChange={e=>setConsent(e.target.checked)} className="mt-0.5 shrink-0"/><span><Link to="/gizlilik" className="font-semibold underline">Kişisel veri bilgilendirmesini</Link> okudum. İletişim bilgilerimin bu teklif talebini değerlendirmek ve benimle iletişim kurmak için kullanılmasını kabul ediyorum. Bu bir ticari pazarlama izni değildir.</span></label>
              <p className="text-xs leading-relaxed text-slate-500">Sağlık belgesi, kimlik görüntüsü, kişisel sertifika veya hassas veri göndermeyin. Kartla ödeme alınmaz.</p>
              <button disabled={saving} className="w-full rounded-lg bg-slate-950 px-4 py-3 text-sm font-bold text-white hover:bg-slate-800 disabled:cursor-not-allowed disabled:opacity-50" type="submit">{saving?'Talep kaydediliyor...':'Teklif talebini gönder'}</button>
              {notice && <p role="status" className="rounded-md border border-sky-200 bg-sky-50 p-3 text-sm text-sky-900">{notice}</p>}
              {sentToClient && <p role="status" className="rounded-md border border-emerald-200 bg-emerald-50 p-3 text-sm font-semibold text-emerald-900">Talebiniz Atlas Endüstri Ağı sistemine kaydedildi. {savedId && <span className="block pt-1 text-xs font-normal">Takip numarası: {savedId}</span>} En kısa zamanda e-posta üzerinden dönüş yapılacaktır.</p>}
              {error && <p role="alert" className="rounded-md border border-red-200 bg-red-50 p-3 text-sm text-red-900">{error} <a href={mailto} className="underline">Doğrudan e-posta gönder</a></p>}
            </form>
          </div>
        </section>
        <section className="mx-auto max-w-6xl px-4 py-10 sm:px-8">
          <div className="flex items-start gap-3 rounded-xl border border-amber-200 bg-amber-50 p-5 text-sm text-amber-950"><ShieldAlert className="shrink-0" size={21}/><div><strong>Pilot dönem bilgilendirmesi:</strong> Atlas Endüstri Ağı henüz ticari açılış hazırlığındadır. Bu ekran teklif talebi toplar, online ödeme veya otomatik iş sözleşmesi oluşturmaz. Hizmet ancak yazılı kapsam, yasal/faturalama düzeni ve tarafların onayı sağlandıktan sonra sunulabilir. İşe yerleştirme ve işçi temini hizmeti kapsamında faaliyet yürütülmez. Platformdaki örnek proje ve firmalar gerçek müşteri referansı değildir.</div></div>
        </section>
      </main>
      <div className="border-t border-slate-200 bg-amber-50 px-4 py-6 text-center text-sm"><strong>Çalışan emeğine güvence:</strong> Maaşlı veya yevmiyeli çalışmanın tüm hukuki koşulları denetlenmelidir. <Link className="font-bold text-amber-800 underline" to="/calisan-haklari">Çalışan hakları ve sözleşme ilkeleri</Link></div>
      <div className="border-t border-slate-200 bg-white px-4 py-6 text-center text-sm text-slate-700">Sorunuz mu var? <Link to="/destek" className="font-bold text-amber-700 underline">Atlas Destek Merkezi</Link> üzerinden takip numaralı talep bırakabilirsiniz.</div>
      <footer className="border-t bg-slate-950 px-4 py-7 text-center text-xs text-slate-300">Atlas Endüstri Ağı · Türkiye ve uluslararası pazarlar için pilot B2B sanayi işbirliği hizmetleri · <a href={'mailto:'+MAIL} className="underline">İletişim</a></footer>
    </div>
  );
}

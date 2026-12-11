# Atlas Endüstri Ağı — Base44 → Render/Neon özellik eşitliği yol haritası
Güncelleme: 12 Kasım 2026. **Atlas Earth ayrı projedir: dokunulmaz.**

## Kesin hedef ve bitiş ölçütü
Orijinal Base44 uygulamasının tasarımını, 43 sayfasını, tüm menüleri, 32 veri modelini,
13 sunucu işlevini, kimlik doğrulamayı, firma/üyelik yetkilerini, teklif–proje–ihale
akışlarını ve gerekli dosya/bildirim işlemlerini Render/Neon'da **gerçekten çalışır** duruma
getirmek. Kopya/yeniden tasarlanan bir pilot nihai ürün değildir.
Kullanıcı yolları (aç → kayıt → değişiklik → başka oturumda gör → izin kontrolü)
uçtan uca geçmeden görev "tamamlandı" denemez.

## Doğrulanan durum
- Orijinal kaynak arşivi: 238 dosyanın 237'si. Eksik olan büyük **src/pages/CommercialServices.jsx**;
  mevcut arayüzde bu sayfanın geçici karşılığı var, özgünüyle aynı değil.
- Orijinal React arayüzü ayrı Render statik serviste: **Live**, menü yönlendirmesi hash tabanlı.
- Neon Auth (Better Auth) açık; e-posta doğrulaması ve trusted origins yapılandırıldı.
  Base44 kullanıcı şifreleri/oturumları transfer edilmedi.
- Neon'da 327 eski kayıt aktarıldı; sahiplik eşleştirmesi yapılmadığı için kayıtlar
  kullanıcı oturumlarından görünmez. Bu bir **güvenlik kuralıdır**, eksik kayıt değil.
- Sahiplik kontrollü yeni CRUD altyapısı yalnızca Project, WorkRequest, Offer,
  WorkerProfile, Team ve Company için taslak kayıtlarla sınırlı.
  Bu bir uçtan uca iş akışı testi yerine geçmez.
- Yalnızca kaynak-kontrolünden geçmiş ve yayımlanabilir ilanları dönen
  `/api/tenders` Render API'si var. Tarih ve kaynak geçerliliği yeniden kontrol edilmeli.
- Mevcut bağımsız pilot / orijinal önizleme ayrı kalır; eski Base44 sitesi kapatılmaz.

## Kritik kalan bloklar (tamamlanmış DEĞİL)
1. [ ] **Orijinal kaynak eşitliği:** CommercialServices.jsx dosyasını güvenilir biçimde
       elde et veya mevcut ekranın işlevsel eşitliğini karşılaştırmalı doğrula.
2. [ ] **Giriş ve hesap:** e-posta doğrulamalı gerçek kayıt/giriş/çıkış ve parola sıfırlama
       testleri; mevcut Base44 kullanıcılarının güvenli yeniden daveti.
3. [ ] **Firma/çoklu kullanıcı yetkileri:** CompanyMember, şirket doğrulaması, roller,
       organizasyon sahipliği, çalışan görüntüleme, RLS ve yönetici onayı.
4. [ ] **Proje → iş talebi → teklif → karar → bildirim:** farklı firmalar ve taraflar
       arasında izinli veri paylaşımı ve tüm durum geçişleri.
5. [ ] **İhale işlemleri:** yayımlama/onay, teknik şartname ve iş paketi, analiz,
       eşleştirme ve bildirim/abonelik.
6. [ ] **Belgeler/İSG:** dosya yükleme/indirme, erişim, depolama, silme ve audit.
7. [ ] **Ticari panel:** 1 iş kalemi / bölge, en çok 3 aday, 2–4 sayfalık rapor,
       başlangıç 2.900 TL; ödeme/fatura ancak yasal yükümlülükler tamamlanınca.
8. [ ] **Yönetim:** raporlama, destek, güvenlik, üyelik daveti ve doğrulama masaları.
9. [ ] **Kaynak özellikleri:** 13 orijinal backend fonksiyonunun eşdeğerlerini gerçek
       kimlik doğrulama ve sunucu tarafı kontrolle taşı.
10. [ ] **Tam kabul:** 43 sayfa, 32 şema, 13 fonksiyon ve kritik role-journey testleri
       için PASS/FAIL kanıtı; örnek değil gerçek kontrollü akışlar; geri dönüş planı.

## Orijinal 13 Base44 fonksiyonu (henüz birebir taşınmadı)
- industryGuide
- publicCaptchaConfig
- notifyOfferSubmission
- decideOffer
- analyzeTenderDocument
- submitServiceInquiry
- verifiedPartnerDirectory
- tenderMatches
- submitSupportTicket
- inviteCompanyMember
- submitCompanyVerification
- linkTenderTechnicalDocument
- listPublishedTenders

## Güvenlik ve yürütme kuralları
- GitHub hâlâ Public; sırlar, gerçek kişi kayıtları, müşteri belgeleri, DB URL'leri
  veya e-posta/telefon listeleri depoya işlenmez. Gizli kod/özel veri dağıtımı
  öncesi depo görünürlüğü ve erişimden emin ol.
- Uygulamada "admin" rolünü yalnızca tarayıcı verisine dayanarak tanımlama.
  Backend'de roller, RLS, ekip/firma sınırları, erişim kayıtları zorunlu.
- UI düğmesi, yanlış veya eksik işlemi başarılı göstermemeli.
- Artifaktların ve kodun testleri, canlı HTTP kontrolü ve DB sonuç doğrulaması olmadan
  hiçbir modülü çalışır sayma.
- Atlas Earth ve eski Base44 sitesi güvenli nihai geçişe kadar ayrı kalır.

## Son teknik düzeltme
Base44 orijinal kodundaki `filter()` kullanımları bazı sayfalarda `page.items`,
bazılarında doğrudan dizi bekliyor. Adaptör bu iki tüketimi uyumlu hale getirir;
şirket sahipliği için `created_by_id` alanını gerçek Neon oturumunun kullanıcı
kimliğiyle eşler. Bu **yalnızca** yeni sahip olunan kayıtların ekranlara düşmesine
yardımcı olur, bütün modüllerin tamamlandığını göstermez.

## 15 Kasım 2026 — firma üyeliği geçiş adımı
- [x] Neon üzerinde doğrulanmış firma sahibine bağlı, RLS ile korunan `company_members` tablosu.
- [x] Üye daveti oluşturma, doğrulanmış e-posta ile kabul etme, üye listesini sadece firmaya yetkili kişiye sunma; güvenlik nedeniyle sistem otomatik e-posta gönderildiğini iddia etmez.
- [x] Orijinal `Firmalar` ekranı ve `getMyCompany` fonksiyonu davet/üyelik akışına bağlandı; üye, firma sahibi yetkisi kazanmaz.
- [x] İlgili migration SQL'i GitHub'a eklendi; Direct SELECT anon ve authenticated için kapalı.
- [ ] **Canlı kabul testi:** Neon Auth üzerinde doğrulanmış iki gerçek test hesabı olmadığından henüz uçtan uca davet/kabul akışı doğrulanmadı.
- [ ] Firma üyeleri için proje/teklif iş akışı yetki devirleri, üye davet e-postası ve tüm 13 Base44 fonksiyonunun eşdeğerleri hâlâ eksik.

## 15 Kasım 2026 — Bildirim işlemleri
- [x] Bildirim okundu işlemleri Neon Auth kimlik doğrulaması ve sunucu tarafı sahiplik kontrolüyle bağlandı.
- [x] Tekli ve toplu okundu işaretleme sadece kendi bildirimlerinde; başka kullanıcının bildirimini güncelleme reddedilir.
- [ ] Canlı doğrulanmış kullanıcı testleri yapılmadan tam işlevsel olduğu iddia edilmez.

## 29 Kasım 2026 — Faz 2 devam (CommercialServices ve industryGuide)
- [x] Kurtarılan özgün `CommercialServices.jsx` entegrasyonu doğrulandı (`publicInquiry.js` -> `/api/inquiries`, Base44 ve harici PDF linki kaldırıldı).
- [x] Özgün 13 Base44 sunucu fonksiyonu (`/root/ATLAS/recovery/atlas-original.zip`) mevcut bağımsız backend ve Neon RPC'lerle karşılaştırıldı.
- [x] Eksik `industryGuide` fonksiyonu ücretli LLM API kullanmadan deterministik Türkçe süreç yönlendiricisi olarak `backend/industry_guide.py` ve `POST /api/industry-guide` ucuna taşındı; `IndustryAssistant.jsx` yeni `src/lib/industryGuide.js` istemcisine bağlandı (`test_industry_guide.py` 4/4, `industryGuide.test.mjs` 5/5).
- [ ] Kalan eksik sunucu fonksiyonları: `verifiedPartnerDirectory`, `submitCompanyVerification`, `tenderMatches`, `linkTenderTechnicalDocument`, `analyzeTenderDocument` (ayrıca `main` dalındaki `/api/tenders`, `/api/captcha-config` ve CORS henüz `recovery/original-ui-parity` ile birleştirilmedi).

## Faz 2 dağıtım ve geri dönüş kontrolü

1. Aday commit SHA’sını ve mevcut Render API ile statik arayüzün çalışan deploy kimliklerini ayrı ayrı kaydet. Neon test dalında kullanılacak şemaları, API rolünü ve uygulama rolünü tanımla. Uygulama bağlantılarında yalnızca ilgili Atlas Endüstri Ağı ortamının kimlik bilgilerini kullan.
2. Adayı önce test ortamında çalıştır. SQL migrasyonlarını sırayla uygula. Üretimden kopyalanan veri gerekirse test dalındaki erişimi kısıtla ve örnek kullanıcı akışlarında sentetik kayıtlar kullan. Uygulama rolüyle API erişimini, gerçek Neon Auth test hesabıyla e-posta ve rol akışlarını doğrula.
3. Aynı aday SHA’dan FastAPI ve React derle. React tarafında `VITE_ATLAS_API_BASE`, `VITE_NEON_AUTH_URL` ve `VITE_NEON_DATA_API_URL` değerlerinin test ortamına ait olduğunu doğrula. Kabul sırasında iki farklı üye ve bir yöneticiyle firma, destek, proje ve teklif akışlarını çalıştır. Anonim tarayıcıda yalnızca yayımlanabilir içeriğin göründüğünü kontrol et.
4. Veri aktarımı öncesi model bazında kaynak/hedef sayısını, kaynak kimliği eşleşmesini, demo ayrımını ve sahipsiz kayıtların üyelere kapalı kaldığını kaydet. Gözden geçirilen SQL listesi ve veri farklarıyla birlikte test dalı sonuçlarını PR’a ekle.
5. Üretim geçişinden önce çalışan deploy'ların kimliklerini ve Neon geri dönüş noktasını kaydet. Şema değişikliklerinin eski uygulama sürümüyle birlikte çalışabildiğini test et. Yetki veya kayıt kaybı görülürse trafiği önceki doğrulanmış API ve React deploy’larına döndür. Şema geri alma, bir üretim geri yüklemesinin yeni müşteri işlemlerine etkisi değerlendirildikten sonra ayrıca uygulanır.
6. Geri dönüş provasını test ortamında yap. Önceki sürümle sayfaları ve sağlık kontrolünü aç, yeni sürümde yazılan sentetik talebin kaydını koruduğunu doğrula ve tekrar aday sürüme dön. Gerçek üretim geçişi ve geri dönüş provası henüz doğrulanmadı.

## 4 Aralık 2026 — Güncel işlev durumu
- `submitCompanyVerification`: sahiplik korumalı başvuru RPC ve özgün özet ekranı bağlı; özel dosya aktarımı ve gerçek Neon kabulü açık.
- `analyzeTenderDocument`: yönetici rotasında sınırlı yerel CSV ön analizi eklendi; kalıcı sunucu işlevi değildir.
- `linkTenderTechnicalDocument`: güvenli özel dosya ve sunucu eşleştirmesi henüz açık.
- Ayrı Faz 2 statik test sitesi b11be18 ile live, üretim bağlantıları kapalı. Bitiş kriterleri değişmedi.

- Teknik TXT / tam poz eşleştirmesi yerel önizlemeye eklendi. Kaynak satırı, tekrar ve eksikler görünür; kalıcı özel dosya ve sunucu bağlantısı halen açık.
- Özel yönetici ihale taslağı kayıt RPC'si eklendi; kaynak doğrulaması ve kullanıcı ekranı bağlantısı bekliyor. Üretime uygulanmadı.
- Özel ihale taslakları için ayrı salt okunur yönetici paneli ve doğrulamalı istemci eklendi; yeni CI ve gerçek Neon kabulü bekliyor.

## 6 Aralık 2026 — Özel taslak kaynak metni
- CSV önizlemesinden özel taslak oluşturma UI/RPC bağlantısı için dört CI başarılı. Kaynak CSV/TXT metni için sahiplik korumalı, içeriksiz makbuzlu aday karantina RPC'si eklendi; yeni PostgreSQL CI, kaynak doğrulaması, eşleştirme, silme ve gerçek Neon kabulü açık. Üretime uygulanmadı.
- Özel kaynak metni CI başarılı; kayıtlı teknik TXT için deterministik özel sunucu eşleştirme ve bekleyen inceleme kaydı aday SQL olarak eklendi. Yeni CI, kaynak CSV karşılaştırması, okuma/UI, saklama/silme ve gerçek Neon kabulü açık.
- Özel teknik eşleştirme CI başarılı; sahiplik korumalı, sınırlı sonuç okuma RPC'si eklendi. Yeni CI, arayüz ve gerçek kabul açık.
- Özel teknik okuma CI başarılı; yönetici detayına doğrulamalı salt okunur sonuç paneli eklendi. Aday CI, kaynak aktarımı, eşleştirme başlatma, CSV doğrulaması ve gerçek kabul açık.
- Özel teknik sonuç UI CI başarılı. Kaynak CSV/TXT metni için açık yükleme ve kayıtlı TXT eşleştirme başlatma UI/RPC bağlantısı eklendi; aday CI, bağımsız CSV doğrulaması, saklama/silme ve gerçek Neon kabulü açık.
- Özel kaynak yükleme ve eşleştirme UI CI başarılı. Kayıtlı CSV ile taslak kalemlerinin bağımsız sunucu karşılaştırması eklendi; yeni CI, UI, saklama/silme ve gerçek Neon kabulü açık.
- Özel CSV karşılaştırma SQL CI başarılı; doğrulamalı yönetici UI bağlantısı eklendi. Aday CI, kaynak silme/saklama ve tam kabul açık.
- Özel CSV karşılaştırma UI CI başarılı. Özel taslak ve kaynaklarının açık onaylı atomik silme RPC/UI ve içeriksiz tekrar makbuzu eklendi; aday CI, saklama süresi, yedek politikası, diğer belge türleri ve gerçek Neon kabulü açık.
- Özel taslak silme CI başarılı. 41 etkin rota için menü tutarlılığı ve izole anonim mobil erişim testi CI'ya eklendi. Aday CI, gerçek kullanıcı/rol işlevleri ve tam kabul açık. MFA/OAuth etkin değil.
- 41 etkin rota anonim mobil CI başarılı. Belgeler & İSG için yalnız mesleki yeterlilik/İSG eğitim özel metadata notları aday RPC/UI olarak eklendi; dosya, sağlık, doğrulama, silme/saklama ve gerçek kabul açık.
- Özel notlar CI başarılı; kişisel not silme, firma karantina yükleme UI ve 25 aday migration sırası envanteri eklendi. Aday CI, tarama/kanıt, kişisel dosya, saklama ve gerçek Neon kabulü açık.
- Toplu belge işlemleri CI başarılı; oturum/JWT kimliği, eski oturum yanıtı ve hesap önbelleği izolasyonu eklendi. Aday CI, gerçek Neon SDK/JWT ve tam kabul açık.
- Oturum izolasyonu CI başarılı. Aktarılmış kamu araştırma kayıtlarına yönelik yönetici yayın/geri çekme RPC/UI eklendi; yeni fırsat oluşturma, aday CI ve gerçek kamu görünümü kabulü açık.
- Özel yönetici proje fırsatı ve 11 kontrol maddesi atomik RPC/UI eklendi; CI, yeni fırsatların kamu görünümüne bağlanması, eski kayıt eşitliği ve gerçek kabul açık. Neon free_v3 doğrulandı, boş test projesi oluşturma aracı reddedildi; üretim değişmedi.
- Özel fırsat CI başarılı. İki özel pilot kayıt altyapısı ve 32 kaynak model/13 işlev kabul envanteri eklendi. Aday CI, gerçek kullanıcı/rol ve tam eşitlik açık.
- İki özel pilot CI başarılı. Mobil React → geçici PostgreSQL kabul testi (pilotlar, kişisel belge notu, dört sentetik hesap) eklendi. Aday CI ve gerçek Neon/Render kabulü açık.
- Tarayıcı rol kabulünün ilk push testi başarısız; ayrı Vite portu, gerçek fixture rol RPC doğrulaması, Dashboard hata görünümü ve tanı eklendi. Yeni CI ve gerçek kabul açık.
- 19b3aa9 rol kabulü Vite başlangıcında başarısız oldu; rol kabulü ayrı runner/job'a taşındı, startup tanısı eklendi. Yeni CI ve gerçek kabul açık.
- 2db295c genel/derleme/SQL başarılı, iki rol kabulü pilot oluşturma öncesi başarısız. Pozitif tam sayı çalışan sayısı native form min/step kusuru düzeltildi; gerçek HTTP mutasyon ve geçerlilik beklentileri eklendi. Aday CI açık.
- 54282d8 gerçek verimlilik oluşturma HTTP 200 doğrulandı; aynı URL yeniden açma test kusuru düzeltildi. Esnek görev güncelleme/izolasyon ve sentetik PostgreSQL yedek/geri yükleme provası eklendi; aday CI ve gerçek üretim kabulü açık.
- 33178af dört CI başarılı; iki pilot ve belge notu için mobil PostgreSQL rol kabulü ve fixture geri yükleme kanıtlandı. Proje fırsatı 9 aşama/11 madde kabulü ve geri yükleme kontrolü eklendi; aday CI ve gerçek Neon kabulü açık.
- b0a199e proje kabulü kaynak doğrulaması seçimi adımında başarısız; açık kontrol adları ve eşzamanlı seçim/RPC tanısı eklendi. Tam kabul yok.
- 6f97172 kaynak/teklif mutasyonları HTTP 200; asenkron kontrollü kutu kabulü gerçek sunucu yanıtı ve yeniden açılış durumuna bağlandı. Aday CI açık.

- Yasal hazırlık salt okunur, oturum bağlı önizleme adayı; yazma ve belge doğrulama açık.

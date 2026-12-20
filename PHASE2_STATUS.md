# Atlas Endüstri Ağı — independent network phase 2

## 20 Aralık 2026 — Ayrı Neon test veritabanı

- 2e95cae için dört iş akışı geçti. Mobil karantina denetimleri ve 123 Node testi başarılı.
- Ayrı ve boş test projesinde Neon Auth e-posta OTP, doğrulanmış hesap zorunluluğu ve atlas_app ile sınırlı Data API etkin. Genel varsayılan tablo yetkisi verilmedi. Test temel şeması ve 31 aday SQL dosyası uygulandı. 20 tablonun tamamında RLS açık, 3 görünüm ve 49 işlev var. Kimliksiz kayıt, rol ve tarama isteklerinin üçü de HTTP 401 döndü.
- Yeni CI provası boş ve geçici bir PostgreSQL veritabanında temel şemayı, adayları, son izinleri, iki kullanıcı ve engelli yönetici kısıtlarını kontrol eder. Yalnız CI kimliği sentetiktir. Bu betikler üretim kurulumu için değildir.
- Gerçek kullanıcı girişi ve tam işlev eşitliği ayrıca kanıtlanmalı. MFA, OAuth izin akışı ve imzalı tarama işçisinin canlı işletimi kapsam dışında kalan açık işlerdir. Ana sistem değiştirilmedi.

## 20 Aralık 2026 — Karantina durumunun mobil doğrulaması

- 1894fe2 üzerinde gerçek ClamAV ile sentetik imza ve zararsız girdi kontrolü geçti. İki PostgreSQL destek işi de başarılı. 156253326403 numaralı mobil test, firma sahibinin başvuru özetinde belge tarama metnini ararken zaman aşımına uğradı.
- Tarama durumu belge panelinde yüklemeden hemen sonra ve panel yeniden açıldığında kontrol edilir. Yönetici kontrolü de korunur. Yeni testin sonucu CI üzerinden ayrıca doğrulanmalı. Üretim kurulumu ve bağımsız Neon Auth kabulü henüz yapılmadı.

## 20 Aralık 2026 — Özel belge tarama işçisi

- e906c1f dört CI başarılı (50637890155, 50637890125, 50637895747, 50637895752). Mobil dosya seçimi, iade ve hesap izolasyonu geçici PostgreSQL ile geçti.
- Tek dosyalık yerel ClamAV işçisi, içerik özeti kontrolü, özel tarama sonucu, geri çekmede silme, hata sonrası bekleme ve sahip/yönetici durumları eklendi. Otomatik belge veya şirket onayı yok.
- Ayrı işçi hesabı sadece atlas_app şeması USAGE ve next_document_scan(), finish_document_scan(uuid,bytea,text) EXECUTE almalı. Tarayıcı rolleri yetkisiz kalır. ATLAS_SCANNER_DSN yalnız izole işçide tanımlanır. Güncel imza verisi ve ayrıcalıksız, yalıtılmış Linux ortamı gereklidir. python -m backend.document_scan bir iş alır. Üretime kurulum yapılmadı.
- Yerelde 26 Node ve 3 Python testi geçti. Gerçek programla sentetik imza kontrolü ve PostgreSQL yetki denetimleri CI adayıdır. Gerçek Neon Auth ile MFA ve OAuth onay hizmetleri doğrulanmadı.

## 20 Aralık 2026 — Mobil firma sahibi ve belge akışı

- 6223054 için dört iş akışı geçti (50637630220, 50637630228, 50637634549, 50637634625). 122 Node testi, PostgreSQL iade ve tekrar başvuru senaryosu, mobil yönetici iadesi ve geri yükleme başarılı.
- Kayıtlı belge ve başvuru özetine formu yeniden yazmadan erişim eklendi. Belgelerden özete ilerleme de artık profil güncellemesi yapmaz. Form oluşturma ve güncelleme ekrandaki kullanıcıyla eşleştirilir.
- İki firma sahibinin birbirinin başvuru sonucunu görememesi, mobil dosya seçimi, onay, yönetici özeti, geri çekme ve geri yükleme için CI senaryosu genişletildi. Gerçek tarama, belge onayı ve bağımsız Neon kimlik testi açık. Yeni adayın CI sonuçlarını kontrol edin.

## 20 Aralık 2026 — Eksik belgeli firma başvurusunun iadesi

- 4fe6866 için 50636499216, 50636499217, 50636503953 ve 50636503955 başarılı. 120 Node testi, mobil ihale ve karantina işlemleri ile geçici PostgreSQL geri yüklemesi geçti.
- Başvurunun şirket ve belge sahipliği satır kilidi altında tekrar denetlenir. Kendi firmasını iade etme, eksiksiz dosya iadesi ve aynı başvuruyu iki kez kapatma engellenir. İşlem özel kayıt bırakır. Firma sahibi iade edilen belge türlerini görür, kanıtı yeniden sağlanınca başvurabilir. Hesap değişiminde firma formu yeniden açılır.
- Yerelde 25 hedefli Node testi ve sözdizimi kontrolleri geçti. Yeni SQL, iki yönetici ve yeniden başvuru kontrolleri CI üzerinde doğrulanmalı. Karantinadan gerçek taramaya geçiş, yetkili belge onayı, bağımsız Neon Auth ve tam işlev eşitliği açık. Üretim değişmedi.

## 20 Aralık 2026 — Firma doğrulama oturumu ve belge geri çekme provası

- 7e1369b genel işler, React derlemesi, PostgreSQL ve ihale mobil adımları başarılı. Rol testinin son SQL kontrolünde blok ayıracı hatalıydı (156245975918). Ayıraçlar düzeltildi. Önceki çalışmada yedek kabulü tamamlanmadı.
- Yönetici belge/başvuru kuyrukları ve firma sahibi başvuru durumu/gönderimi artık ekrandaki kullanıcı kimliğiyle bağlı oturum gerektiriyor.
- Sentetik yükleme, tekrar, başka üye ve yönetici erişim sınırı, mobil yönetici özeti, sahibi tarafından geri çekme, yenileme ve geri yükleme sonrası silinme kontrolleri eklendi. Dosya içeriği tarama ve resmî belge onayı etkinleştirilmedi.
- Yerelde 23 hedefli Node testi ve sözdizimi kontrolleri geçti. Bu sürüm için CI sonucu ayrıca doğrulanmalı. Bağlı Neon projesinde yalnız production dalı listelendi. Gerçek Auth kabulü açık.

## 20 Aralık 2026 — İhale yayın süresi ve eşzamanlı yönetici işlemleri

- 8a7744f için push 48719510654/48719510749 ve PR 48719516926/48719516948 başarılı. Mobil rol ve PostgreSQL adımları sentetik kimliklerle geçti.
- İhale yayını için son dakika dahil süre kontrolü (Türkiye saati), yönetici değişiminde panel sıfırlama, eski liste yanıtlarını ve yinelenen tıklamaları engelleme eklendi. Aday yayın fonksiyonunu içeren SQL güncellendi, üretime uygulanmadı.
- Yerel yayın birim testleri 4/4 başarılı. Mobil betik ve Python köprüsü sözdizimi geçti. Yeni PostgreSQL ve tarayıcı kontrolleri CI bekliyor. İki yöneticinin yayın/çakışma/geri çekme işlemleri, üye reddi ve geri yüklenen kaydın gizlilik alanı sınanıyor.
- Gerçek Neon Auth ve özel belge erişimi ile tüm ekran/model/işlev kabulü henüz kanıtlanmadı.

## 11 Aralık 2026 — Yasal inceleme mobil kabul ve geri yükleme adayı

- 9fe0d4f dört CI başarılı (48718668680, 48718668749, 48718676768, 48718676735); özgün React derleme, birim ve geçici PostgreSQL kontrolleri geçti. Bu önceki commit kanıtıdır.
- Mevcut CI-only PostgreSQL fixture'ına beş sentetik yasal kayıt, sahip/yönetici RLS ve dar GET geçidi eklendi. Gerçek uygulama adaptörü ve mevcut üretim adayı RPC kullanılır; yalnız kimlik sağlayıcı sentetiktir. Mobil test: açık onay, üç izinli aşama, kalıcı yeniden okuma, kritik engelin korunması, terminal/demo/eski kayıt kısıtları, iki yönetici ve iki üye izolasyonu, doğrudan yetkisiz ve eski sürüm RPC reddi. Yedek geri yükleme sonrasında aynı kalıcılık, audit ve RLS kontrolleri.
- Bu yeni adayın tarayıcı/SQL testleri henüz yürütülmedi; CI sonucu bekleniyor. Gerçek Neon Auth/Data API ve üretim RLS doğrulaması, özel belge/not kanıtı, özgün işlev eşitliği ve tam kabul açık. Üretim veya özgün kaynak değiştirilmedi.

## 11 Aralık 2026 — Yasal inceleme ekranı bağlantısı

- d95cf45 dört CI başarılı (48718310907, 48718310970, 48718317118, 48718317138). Geçici PostgreSQL support-access 149758217656 ve özgün arayüz birim testi/derleme adımları başarılı; gerçek Neon Auth değil.
- Yöneticiye özel okuma isteği sahiplik, demo/eski kayıt dışlama ve yanıt metadata kontrolleri ile daraltıldı. Yalnız geçerli sürümü olan üç çalışma aşaması için düzenleme formu; açık onay, çift gönderim engeli, hesap bazında yeniden bağlama, sunucu makbuzu ve kalıcı yeniden okuma eşleşmesi eklendi. Kritik engeller, resmî onay/muafiyet ve ödeme güvenliği değişmedi.
- Sürüm ve makbuz eşleşmesi için iki yeni sentetik birim testi eklendi; bu adayın CI sonucu henüz yok. Gerçek mobil tarayıcı→PostgreSQL yasal inceleme akışı, gerçek Neon Auth, belge/not doğrulaması ve tam kabul açık. Önceki yerel test beyanları kanıtlanamadığından düzeltildi; CI kanıtları korunur. Üretim veya özgün kaynak değiştirilmedi.

## 11 Aralık 2026 — Yetkili yasal hazırlık inceleme aşaması

- 5154255 için dört push/PR CI başarılı (48164095035, 48164094911, 48164105242, 48164105249). Özgün ekranın durum düzenleme sözleşmesi salt okunur incelendi.
- Sahibi doğrulanmış, engellenmemiş yöneticiye özel, demo/eski kayıt dışı `LaunchComplianceTask` için yalnız todo/in_review/in_progress geçişleri, açık onay, satır kilidi ve sürüm kontrolü olan aday RPC eklendi. Önceki terminal durum, belge, ödeme, muafiyet ve kritik alanlar değişmez. İşlem başına özel audit kaydı; aynı durum tekrarında yazım yok. Genel CRUD yetkisi genişletilmedi.
- İstemci adaptörü ve dar makbuz doğrulaması eklendi; Üç sentetik birim testi eklendi; yerel çalıştırma kanıtı mevcut değil. PostgreSQL sentetik yetki, sahiplik, sürüm, korunan alan ve audit testleri mevcut CI'ya eklendi; yerel PostgreSQL bulunmadığından yeni SQL testi çalıştırılmadı. Yeni CI henüz sonuçlanmadı.
- UI düzenleme bağlantısı, gerçek Neon Auth, belge doğrulama, not/kanıt saklama ve tam kabul açık. Üretim veya özgün kaynak değiştirilmedi.

## 9 Aralık 2026 — Yasal hazırlık önizleme güvenlik düzeltmesi

- b0fcb7c push/PR dört CI başarılı (47652401787, 47652401778, 47652410359, 47652410345).
- Önizlemenin alanları açık izin listesine indirildi; bilinmeyen öncelik kritik, bilinmeyen durum yapılacak sayılır. Kritik veya belirsiz ücretli operasyon ön koşulu korunur; boş ve tekrar kimlikleri reddedilir. Bu istemci korumasıdır, sunucu yetkisi yerine geçmez.
- Beyan edilen tamamlanma ve muafiyet doğrulanmış belge gibi gösterilmez; yükleme boş sonuçtan ayrılır. Resmî onay, tahsilat veya yeni yazma yolu açılmaz.
- Beş sentetik legalReadiness testi eklendi; yerel çalıştırma kanıtı mevcut değil. Yeni React derlemesi ve tam CI henüz sonuçlanmadı. Yerel git DNS erişimi yok; izinli GitHub bağlayıcısı kullanılır. Sunucu yazma, belge doğrulaması, gerçek Neon Auth ve tam kabul açık. Üretim değiştirilmedi.

## 6 Aralık 2026 — Yasal hazırlık salt okunur güvenlik adımı

- 74825e7 dört CI başarılı (47633399897, 47633399882, 47633405045, 47633404990); dokuz aşamalı proje ve sentetik geri yükleme geçti.
- LaunchComplianceTask önizlemesi oturum kimliğine bağlandı, yönetici rolü sunucu yanıtından kontrol edilir, eski oturum yanıtları atılır. Desteklenmeyen yazma kontrolleri kaldırıldı; bildirilen tamamlanma kritik incelemeyi kaldırmaz. Güvensiz bağlantılar reddedilir. Sentetik birim testleri eklendi; yeni CI bekleniyor. Gerçek yönetici yazma/kanıt doğrulaması ve Neon kabulü açık.

## 6 Aralık 2026 — Kalıcı proje onay kutuları

- 6f97172: genel CI push/PR 47632544522/47632551099 başarılı; iki özgün işte build-original ve support-access başarılı. 47632544548/47632551139 role-acceptance başarısız. Kaynak doğrulaması ve teklif kararı HTTP 200 ile kaydedildi. İlk asenkron kontrollü onay kutusunda Playwright check() sunucu kaydı tamamlanmadan durum değişikliği bekledi; yapışkan önizleme uyarısı da ilk tıklamayı engelledi.
- Kontrol görünür alanın ortasına kaydırılır, normal tıklanır, gerçek RPC makbuzu ve liste yenileme beklendikten sonra işaretli durum doğrulanır. Yedi kontrol yeniden açılışta tekrar doğrulanır. Arayüzde erişilebilir kontrol adları ve yükleme sırasında değişiklik engeli var.
- Yeni CI adaydır. Önceki 33178af rol/geri yükleme kabulü kanıtı korunur; genişletilmiş proje yaşam döngüsü, gerçek Neon Auth ve özgün model/işlev eşitliği tam kabul değildir. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Proje kabulü kontrol adı ve yanıt tanısı

- b0a199e genel CI push/PR 47631927705/47631933566 başarılı. Orijinal UI iş akışları 47631927626/47631933557 başarısız; push build-original ve support-access başarılı. Genişletilmiş role-acceptance, proje oluşturma ve erken/diğer yönetici/üye reddinden sonra kaynak doğrulaması seçimi sırasında yanıt zaman aşımı verdi (test satır 136). Bekleyen promise asıl seçim hatasını gizleyebilir; kesin kök neden kanıtlanmadı.
- Kaynak doğrulaması, teklif kararı ve çözüm modeli için açık erişilebilir kontrol adları eklendi. Aşama metni için test kimliği, seçim ve RPC bekleme işlemlerinin Promise.all ile birlikte ele alınması, başarılı kayıt sonrası yenileme ve gerçek liste yanıtı kontrolü eklendi. Test şartları gevşetilmedi.
- Aday CI açık. Faz 2 tam kabul ilanı yok: gerçek Neon, özgün model/işlev eşitliği ve kalan kabul koşulları sağlanmadı. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Rol kabulü ve yedek geri yükleme başarılı; proje yaşam döngüsü genişletmesi

- 33178af için dört Actions başarılı: 47631559461, 47631559517, 47631565507, 47631565497. Push/PR build-original, support-access ve role-acceptance ayrı ayrı başarılı. Gerçek React + geçici PostgreSQL üzerinde iki pilot oluşturma/güncelleme/yeniden açma, iki yönetici/iki üye izolasyonu, belge notu oluşturma/silme, üye yönetici rota reddi, pg_dump/pg_restore ve geri yükleme sonrası RLS/grant/izolasyon kanıtlandı. Kimlik sentetiktir, gerçek Neon değildir.
- Proje fırsat merkezi kabulü genişletildi: yeni özel kayıt, 11 kontrol maddesi, 9 aşama ve 8 sıralı geçiş, kaynak kontrolü, erken geçiş/stale revision/diğer yönetici/üye reddi, gerçek yeniden açma, yedekten dönüş sonrası kayıt ve izin denetimi. Kontrol maddelerine erişilebilir ad eklendi. Kapsam yeni özel araştırma kaydıdır; yayın veya ihale kazanımı değildir.
- Yeni test adaydır, CI henüz sonuçlanmadı. 32 özgün model, 13 özgün fonksiyon, gerçek Neon Auth/Render ve tam eşitlik açık. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Gerçek sayfa yeniden açma ve fixture geri yükleme

- 54282d8 push 47631336215/PR 47631341400: iki role-acceptance işinde fixture-admin rol/list/create/list RPC'leri HTTP 200; çalışan sayısı native doğrulama hatası giderildi, verimlilik kaydı gerçekten oluşturuldu. Test aynı URL'ye ikinci goto sonrası yeni rol çağrısı beklerken başarısız oldu. Genel CI push/PR başarılı, support-access iki işte başarılı; PR build-original başarılı.
- Her gezinme benzersiz belge sorgusu kullanır, yeni rol yanıtını bekler ve rol/rota kontrollerini korur. Esnek görev güncelleme ve yeniden açma ile ikinci yönetici için her iki pilot izolasyonu eklendi.
- İzole fixture veritabanı için pg_dump/pg_restore provası eklendi. Hem asıl hem geri yüklenen veritabanında kayıt, sürüm, içeriksiz silme makbuzu, RLS/grant ve ikinci yönetici izolasyonu doğrulanır. Bu gerçek üretim geri dönüşü veya Neon Auth provası değildir.
- Yeni CI henüz sonuçlanmadı. 32 model/13 işlev ve gerçek Auth kabulü açık. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Verimlilik formu tam sayı doğrulaması

- 2db295c: genel CI push/PR (47631029262, 47631035367) başarılı; 47631029270 ve 47631035381 içindeki build-original ve support-access başarılı. Her iki role-acceptance işi aynı noktada başarısız: fixture-admin rol RPC'si ve pilot liste RPC'si HTTP 200, fakat pilot oluşturma isteği hiç gönderilmedi.
- Somut form kusuru düzeltildi: worker_count için min=0.01 ve step=1, 10 gibi pozitif tam sayılarda HTML stepMismatch üretir. Minimum 1 yapıldı; kesirli çalışan sayısı hâlâ geçersiz. Kayıt kontrolleri gevşetilmedi.
- Mobil kabul testi örnek 10 çalışanı, 10.5 reddini, formun native validity'sini ve her pilot mutasyonunun HTTP 200 yanıtını açıkça doğrular. Yönlendirme tamamlanması beklenir. Başarısız koşulda alan/yanıt düzeyinde tanı sağlanır.
- Aday CI açık; tam gerçek Neon Auth, veri modeli/fonksiyon eşitliği ve geri dönüş kabulü tamamlanmadı. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Rol kabulü bağımsız CI işi

- 19b3aa9 push 47630790152: support-access, derleme, Node ve önceki anonim mobil/şifre/ticari testler başarılı; yeni rol testi Vite 4176 bağlantısı kurulmadan başarısız oldu. Kök neden loglanmadığı için kesinleşmedi. PostgreSQL fixture ve HTTP köprüsü başladı.
- Rol kabulü artık ayrı runner/job (role-acceptance); önceki doğrulanmış npm run dev ve 4175 kullanılıyor. Sunucu başlatma hatalarında loglar ve kaynak adaptöründe fixture Data API yapılandırması kontrolü var. Rol, kayıt, izolasyon ve silme beklentileri kaldırılmadı.
- Yeni CI henüz sonuçlanmadı; gerçek Neon kimlik doğrulaması ve tam eşitlik açık. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Tarayıcı kabul CI düzeltmesi

- 0a0930d push 47630543915 build-original yeni rol testinde başarısız: yönetici örnek yükleme düğmesi 30 saniyede bulunamadı. Aynı çalışmada önceki anonim mobil/şifre/ticari testler, React derlemesi ve support-access başarılı. Genel CI push/PR başarılı. PR tarayıcı sonucu düzeltme anında henüz tamamlanmamış.
- İkinci Vite sunucusu ayrı 4176 portunda doğrudan süreç olarak başlatılır; önceki npm alt sürecinin aynı portu kullanma ihtimali kaldırıldı. Bu olası kök neden, yeni CI ile doğrulanmalıdır. Test artık her gezinmede sentetik modül, başarılı gerçek rol RPC yanıtı ve beklenen rotayı kontrol eder; hata halinde yalnız sentetik RPC özetini ve test sunucu loglarını verir. İzolasyon testi gerçekten boş listeyi bekler.
- Üye yönetici rotasından döndüğünde Dashboard veri API hatasını yakalar, sahte sıfır/boş kayıt göstermek yerine hata ve tekrar deneme sunar. Fixture kapsam dışı veri yolları kapalı kalır ve bu hata arayüzü de test edilir.
- Aday CI açık; gerçek Neon Auth, tam rol kabulü ve diğer işlevler açık. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — Tarayıcıdan PostgreSQL'e rol kabulü

- bcffc25 için dört Actions başarılı: 47630297716, 47630297658, 47630301445, 47630301500; özgün UI ve PostgreSQL iş akışları tamamlandı.
- Geçici PostgreSQL 17, yalnız CI'da yerel ve sabit RPC allowlist'li HTTP köprüsü, dört sentetik kimlik ve gerçek React veri adaptörüyle mobil rol testleri eklendi. Verimlilik oluştur/yeniden aç/güncelle, esnek görev oluştur/yeniden aç, ikinci yönetici izolasyonu, üyenin yönetici rotasından reddi, belge notu oluştur/yeniden aç/ikinci hesap izolasyonu/sil ve son SQL kayıt doğrulaması aday CI'ya bağlandı.
- Kimlik modülü sentetik; Neon SDK, gerçek e-posta, imzalı JWT, canlı Render veya tam işlev eşitliği kabulü değildir. Yeni test henüz çalıştırılmadı. Üretim veya özgün kaynak değişmedi.

## 6 Aralık 2026 — İki özel pilot ve kaynak kabul envanteri

- 2709978 için dört Actions başarılı: 47629942613, 47629942610, 47629948316, 47629948368; özgün UI ve PostgreSQL işleri başarılı.
- EfficiencyPilot ve FlexibleWorkPilot ekranlarının çalışmayan kayıt çağrıları yerine doğrulanmış yöneticiye özel RLS tablosu ve sınırlı liste/oluşturma/güncelleme RPC'si bağlandı. Sunucu alan, sayı, pay ve inceleme koşullarını doğrular; yalnız taslak veya inceleme bekleyen, yayın ve ödeme yok. Eski kayıtlar otomatik taşınmaz. Tekrar ve sürüm kontrolü var.
- 16 sentetik JavaScript kontrolü başarılı; iki Node testi, izole PostgreSQL izin/tekrar/sürüm/inceleme testi ve 28. migration eklendi. Aday CI açık.
- Base44 salt okunur şema listesi ile 32 özgün modelin adları, alanları, zorunlu alanları ve RLS işlem adları doğrulandı. 13 işlev ve 43 ekran için açık kabul envanteri oluşturuldu; gerçek kabul PASS değildir. Base44 dosya erişimi ücretli plan istiyor; boş Neon proje oluşturma aracı önceki turda reddedildi. Üretim veya özgün kaynak değiştirilmedi.

## 6 Aralık 2026 — Özel proje fırsat ve kontrol listesi

- 5b61ef8 için dört Actions başarılı: 47629439716, 47629439767, 47629444187, 47629444147; iki UI ve PostgreSQL işi başarılı.
- Proje Fırsat ve Operasyon Merkezi'nin çalışmayan ProjectOpportunity/OpportunityTask yazımları yerine ayrı, RLS korumalı, sahibi doğrulanmış yöneticiye özel araştırma kaydı ve 11 atomik kontrol maddesi oluşturma, tekrar koruması, sürüm kontrolü, aşama geçişlerinin sunucu tarafında kontrolü ve UI bağlantısı eklendi. Kontroller yönetici beyanı, yayın/ihale kazanımı değildir. Yeni kayıtlar kamu görünümüne bağlanmaz; eski kayıtlar korunur.
- 14 sentetik JavaScript kontrolü başarılı; iki Node testi ve izole PostgreSQL izin/aşama/tekrar testleri eklendi. 27 migration sırası. Aday CI açık.
- Neon describe_project, list_branches ve Auth konfigürasyonuna salt okunur erişim başarılı. Ücretsiz free_v3 planı, yalnız production dalı doğrulandı. Ayrı boş test projesi create_project isteği Tool not found ile reddedildi. Üretimden veri kopyalanmadı; üretimde yazım/deploy yapılmadı. Gerçek Auth, tam rol/32 model/13 işlev kabulü, eski/yeni fırsat yayın bağlantısı ve geri dönüş provası açık.

## 6 Aralık 2026 — İhale yayın yönetimi aday RPC

- 07740b5 için dört Actions başarılı: 47629120327, 47629120414, 47629124466, 47629124552; özgün UI ve PostgreSQL iş akışları tamamlandı.
- Eski çalışmayan ProjectOpportunity güncelleme çağrısı yerine yalnız doğrulanmış ve engellenmemiş yöneticiye, mevcut kamu görünümünün desteklediği aktarılmış araştırma kayıtları için sınırlı liste ve taslak/yayın/geri çekme RPC'si bağlandı. Özel payload alanları listelenmez; demo ve sahipli özel kayıtlar kapsam dışı. Sunucu İKN, resmî HTTPS adresi, tarih/saat, alan sınırları, açık işlem onayı ve değişiklik sürümünü doğrular. Taslak kaydı eski yayını kaldırır; kaynak kontrolü yönetici beyanıdır, otomatik doğrulama değildir.
- 13 sentetik JavaScript kontrolü başarılı; üç Node testi, izole PostgreSQL yayın/geri çekme ve yetki testleri eklendi. 26 aday migration sırası güncellendi. Yeni CI, gerçek görünüm/Neon ve tarayıcı kabulü açık. Yeni fırsat oluşturma, resmî kaynak doğrulaması, 32 model/13 işlev ve tam rol kabulü halen açık. Üretim veya orijinal Base44 değiştirilmedi.

## 6 Aralık 2026 — Oturum kimliği ve çoklu hesap izolasyonu

- f8308d3 için dört Actions başarılı: 47628923591, 47628923622, 47628929055, 47628929083; özgün UI ve PostgreSQL iş akışları tamamlandı.
- Veri API erişiminde doğrulanmış, engellenmemiş oturum ve JWT subject eşleşmesi zorunlu. Bu istemci tutarlılık kontrolüdür, imza doğrulaması sunucuya aittir. Çok sayfalı okuma, sahip olunan kayıt güncelleme ve destek güncelleme aynı oturuma bağlandı.
- AuthContext eski eşzamansız oturum sonuçlarını geçersiz kılar; çıkışta ve kimlik/rol değişiminde sorgu önbelleği temizlenir, korumalı ekran yeniden bağlanır. Rol sorgusu aday oturuma bağlanır ve oturum tekrar kontrol edilir.
- 19 sentetik JavaScript kontrolü başarılı; üç Node testi eklendi. Aday CI ve gerçek Neon Auth SDK/JWT kabulü henüz yürütülmedi. Neon listeleme aracı tekrar Tool not found döndürdü. 32 model/13 işlev ve tam rol kabulü, dosya tarama ve politika, MFA/OAuth ve geri dönüş provası açık. Üretim değiştirilmedi.

## 6 Aralık 2026 — Toplu belge işlemleri ve migration sırası

- f1ddcf4 için dört Actions başarılı: 47628704194, 47628704183, 47628707695, 47628707685; özgün UI ve PostgreSQL iş akışları tamamlandı.
- Belgeler & İSG özel notları için sahiplik korumalı, açık onaylı silme ve eski istek tekrarını engelleyen içeriksiz makbuz RPC/UI eklendi.
- Firma kayıt panelinde mevcut karantina RPC'sine açık yetki onaylı PDF/PNG/JPEG/WEBP yükleme, boyut ve imza ön filtresi, base64 aktarımı, oturum ve makbuz kontrolü bağlandı. Dosya adı aktarılmaz. Yükleme tarama, kanıt, doğrulama veya erişim onayı değildir. Tarama/kanıta aktarma ve gerçek kullanıcı kabulü halen açık.
- 25 aday migration için bağımlılık sırası envanteri ve statik CI testi eklendi; bu bir bağımsız boş veritabanı bootstrap'ı değildir. Temel şema ve gerçek Auth ön koşulları hâlâ gerekli.
- 14 sentetik JavaScript kontrolü başarılı; üç Node testi, migration envanter testi ve PostgreSQL silme testleri eklendi. Aday CI henüz yürütülmedi. Sağlık belgeleri, kişisel dosya ve işveren paylaşımı kapalı; saklama/yedek politikası, gerçek Neon Auth, 32 model/13 işlev ve tam kabul açık. Üretim veya canlı test dağıtımı değiştirilmedi.

## 6 Aralık 2026 — Belgeler ve İSG bağımsız özel not altyapısı

- c54a04c için dört Actions başarılı: 47628339593, 47628339616, 47628344391, 47628344384; iki özgün UI ve PostgreSQL akışı başarılı, 41 etkin rotanın anonim mobil kontrolü geçti.
- Eski çalışmayan Base44 Certificate yükleme/indirme çağrıları yerine mesleki yeterlilik ve İSG eğitim notu için sahiplik korumalı, ayrı RLS tablosu ve sınırlı liste/oluşturma RPC'si eklendi. Kimlik doğrulanmış, engellenmemiş hesap şartı; tekrar isteği, kota, yanıt kapsamı ve tarih kontrolü var. Özel not, belge veya saha uygunluğu doğrulaması değildir.
- Sağlık türü, belge numarası, dosya içeriği ve işveren paylaşımı etkinleştirilmedi. Özgün ekranın bu özellikleri, silme/saklama, tarama ve gerçek kabul açık. 13 sentetik JavaScript kontrolü başarılı; iki Node testi ve PostgreSQL yetki testleri eklendi. Aday CI henüz yürütülmedi. Üretim değiştirilmedi.

## 6 Aralık 2026 — Etkin rotaların mobil anonim kabul kapsamı

- a14c2f5 için dört Actions başarılı: 47628169450, 47628169528, 47628174277, 47628174329; özgün UI ve PostgreSQL iş akışları tamamlandı.
- App.jsx ve menü kaynaklarından 41 etkin rota (9 genel, 4 kimlik, 28 korumalı, bunların 15'i yöneticiye özel) doğrulandı. MFA ve OAuthConsent etkin değil; kapsam listesi ve statik tutarlılık testi eklendi.
- İzole yerel Chromium koşusunda anonim mobil erişim testi, korumalı rotalarda oturum ekranı, genel ve kimlik rotalarında görünür arayüz ve dış ağ engeli için mevcut CI'ya bağlandı. Bu yalnız anonim erişim ve görünürlük testidir; gerçek rollerle işlevsel kabul değildir. Yeni CI henüz yürütülmedi.
- Neon proje/organizasyon listeleme ve arama araçları Tool not found döndürüyor. Üretim veya canlı test ortamı değiştirilmedi. Gerçek Neon Auth, 32 model/13 işlev işlevsel kabul, MFA/OAuth ve geri dönüş provası açık. Saklama süresi/yedek politikası için ürün sahibi kararı ve uygulama öncesi doğrulama gerekir; mevcut içeriksiz silme makbuzları korunur, otomatik silme etkinleştirilmedi.

## 6 Aralık 2026 — Özel taslak ve kaynak silme

- eac95bc için dört Actions başarılı: 47627918148, 47627918151, 47627921764, 47627921679; iki özgün UI akışında build-original ve support-access başarılı.
- Yalnız doğrulanmış, engellenmemiş taslak sahibi yönetici açık silme onayıyla özel taslak, kaynak metinleri ve teknik sonuçlarını tek işlemde kaldırabilir. İçeriksiz işlem makbuzu yeniden denemede aynı sonucu verir; silinen oluşturma isteği yeniden kullanılamaz. Doğrudan tablo izinleri kapalı. UI açık SİL onayı ve makbuz doğrulamasıyla bağlandı.
- 10 sentetik JavaScript kontrolü başarılı; iki Node testi ve PostgreSQL yetki, atomik silme, tekrar ve çapraz hesap testleri eklendi. Aday CI henüz yürütülmedi. Saklama süresi, yedeklerden fiziksel silme, diğer belge türleri ve gerçek Neon kabulü açık. Neon proje listeleme bağlantısı INVALID_ARGUMENT/Tool not found döndürdü; üretimde işlem yapılmadı.

## 6 Aralık 2026 — Özel CSV karşılaştırma yönetici ekranı

- b5351d5 için dört Actions başarılı: 47627664051, 47627664055, 47627669917, 47627669930; iki özgün UI akışında build-original ve support-access başarılı.
- Kayıtlı CSV sunucu karşılaştırması açık yönetici işlemiyle özel taslak paneline bağlandı. Kaynak yok, fark var, tutarlı ve hata ayrılır. Yanıt kimliği, kalem sayıları, durum ve alan kapsamı doğrulanır; eski sonuç yenilemede ve diğer işlemlerde temizlenir. Bu işlem resmî kaynak doğrulaması, teknik onay veya yayın değildir.
- 14 sentetik JavaScript kontrolü başarılı; iki Node testi CI zincirine eklendi. Aday CI, gerçek Neon ve tarayıcı kabulü açık. Kaynak saklama/silme, özgün 13 işlev ve 32 model/43 ekran uçtan uca eşitliği, gerçek izole Neon Auth ve geri dönüş provası açık. Canlı sistemler değiştirilmedi.

## 6 Aralık 2026 — Özel CSV kaynak/taslak tutarlılık kontrolü

- e1986ea için dört Actions başarılı: 47627483984, 47627483993, 47627488765, 47627488780; iki özgün UI akışında build-original ve support-access başarılı.
- Kayıtlı CSV metni bağımsız sunucu ayrıştırıcısıyla poz, açıklama, birim, miktar ve sıra bazında özel taslakla karşılaştırılır. UTF-8 BOM, CRLF, tırnak, iki ayraç ve ondalık biçimleri, alan ve satır sınırları ile tekrar kontrolü uygulanır. Sahiplik ve yönetici kontrolü sunucudadır; kaynak yok/tutarlı/farklı durumları yalnız sınırlı makbuzla döner. Hatalı kaynak reddedilir. Bu işlem kaynak özgünlüğü, teknik onay veya yayın değildir.
- Sentetik PostgreSQL parser, rol, sahiplik, eşitlik/fark, hatalı kaynak, veri sızıntısı ve değişmezlik testleri mevcut CI zincirine eklendi. Yerelde SQL yürütülmedi; aday CI bekliyor. İstemci bağlantısı, saklama/silme, resmî kaynak doğrulaması ve gerçek Neon kabulü açık. Üretim veya canlı test dağıtımı değiştirilmedi.

## 6 Aralık 2026 — Özel ihale kaynak aktarımı ve eşleştirme başlatma

- 410aea6 için dört Actions başarılı: 47627276826, 47627276842, 47627279986, 47627280008; iki özgün UI akışında build-original ve support-access başarılı.
- Özel yönetici taslağında açık kullanıcı işlemiyle CSV/TXT metni kayıt RPC'sine ve kayıtlı TXT eşleştirme RPC'sine bağlandı. UTF-8, byte sınırı ve makbuz kimliği/sayısı kontrol edilir; dosya adı aktarılmaz, kaynak değişimi yok, oturum kontrolü ve işlem kilidi korunur. Başarılı makbuzdan sonra yetkili okuma yeniden yapılır; hata, kaynak doğrulaması veya teknik onay sayılmaz.
- 23 sentetik JavaScript kontrolü başarılı; üç Node testi mevcut CI zincirine eklendi. Aday CI, tarayıcı ve gerçek Neon kabulü henüz doğrulanmadı. CSV'nin bağımsız sunucu doğrulaması, silme/saklama, kaynak doğrulama ve özgün tam işlev eşitliği açık. Canlı sistemler değiştirilmedi.

## 6 Aralık 2026 — Özel teknik sonuç yönetici arayüzü

- 267e2a4 için dört Actions başarılı: 47627047475, 47627047515, 47627052297, 47627052310; iki özgün UI akışında build-original ve support-access başarılı.
- Özel taslak detayına salt okunur teknik sonuç paneli bağlandı. Kaynak metadata, eşleşmiş tarif/satır, eksik, tekrar ve cetvel dışı kodlar ayrı gösterilir; boş durum ve hata ayrılır. Yanıt kimliği, alan kapsamı, bekleyen inceleme, taslak kodları ve sonuç tutarlılığı istemcide doğrulanır. İstek oturumu kontrol edilir, eski asenkron cevaplar kullanılmaz.
- 14 sentetik JavaScript kontrolü başarılı; üç Node testi mevcut CI zincirine eklendi. Aday CI, tarayıcı ve gerçek Neon kabulü henüz doğrulanmadı. Kaynak yükleme, sunucu CSV doğrulaması, eşleştirme başlatma UI, saklama/silme ve özgün tam eşitlik açık. Üretim veya canlı test dağıtımı değiştirilmedi.

## 6 Aralık 2026 — Özel teknik eşleşme salt okunur RPC

- 1065ae6 için dört Actions başarılı: 47626815982, 47626815969, 47626820985, 47626821010; iki özgün UI akışında build-original ve support-access başarılı.
- Yalnız doğrulanmış, engellenmemiş taslak sahibi yönetici kaynak türü/byte sayısını ve kayıtlı teknik eşleşme sonucunu okuyabilir. Kaynak yok, kaynak var ama eşleştirme yapılmadı ve inceleme bekleyen sonuç ayrıdır. Tam kaynak metni, eşleşmeyen tarif metni ve iç alanlar dönmez; sadece eşleşmiş tarif ve satır referansı okunur. Onay/yayın veya yazma yok.
- Sentetik PostgreSQL testleri doğrudan erişim, rol, sahiplik, boş durum, kaynak metadata, eşleşme alan kapsamı, iç alan sızıntısı ve salt okunur davranış için mevcut CI zincirine eklendi. Bu ortamda SQL çalıştırılmadı; yeni adayın CI sonucu bekliyor.
- UI bağlantısı, kaynak yükleme, CSV sunucu doğrulaması, saklama/silme ve gerçek Neon kabulü açık. Canlı sistemler değiştirilmedi.

## 6 Aralık 2026 — Sunucu tarafında özel teknik TXT eşleştirmesi

- 71d9a55 için dört Actions başarılı: 47626556768, 47626556773, 47626561418, 47626561373; iki özgün UI akışında build-original ve support-access başarılı.
- Aday RPC yalnız doğrulanmış, engellenmemiş taslak sahibi yöneticinin daha önce saklanan teknik TXT metnini ayrıştırır. Açık POZ/GASKI.BO başlıkları, Türkçe I dönüşümü, satır referansı, tam kod, tekrar, eksik ve eşleşmeyen poz ayrımı uygulanır. Sonuç ayrı RLS tablosunda bekleyen inceleme olarak saklanır; içeriksiz makbuz, üst taslak kilidi ve aynı sonucun tekrarında değişmezlik sağlanır.
- Sentetik PostgreSQL testleri yetki, çapraz yönetici, kaynak yokluğu, BOM/CRLF, Türkçe I, tekrar, eksik ve eşleşmeyen kod, hatalı başlık, boş/uzun tarif, içerik sızıntısı ve onay ayrımını kapsar. Yerel PostgreSQL çalıştırıcısı mevcut değil; yeni SQL henüz yürütülmedi, CI bekliyor.
- Kaynak CSV'nin taslakla bağımsız sunucu doğrulaması, teknik kaynak ekranı, eşleşme sonuçlarının yetkili okuma RPC'si, tam özgün işlev eşitliği, saklama/silme ve gerçek Neon kabulü açık. Bu adım belge doğrulaması, onay veya yayın değildir. Üretim ve canlı test dağıtımı değiştirilmedi.

## 6 Aralık 2026 — Özel ihale kaynak metni karantinası

- 32d9cdf için dört CI başarılı: 47626220599, 47626220643, 47626223899, 47626223910; iki özgün UI akışında build-original ve support-access başarılı.
- Aday SQL, yalnız doğrulanmış ve engellenmemiş yöneticiye kendi özel taslağına bir CSV ve bir TXT kaynak metni ekleme olanağı sağlar. Her tür 1 MB UTF-8 metinle sınırlıdır; üst taslak kilidi altında aynı metin tekrarında kayıt değişmez, farklı içerikle sessiz değiştirme reddedilir. Doğrudan tablo izinleri kapalı, makbuz içeriksizdir. Taslak başına en fazla iki kayıt ve önceki 500 taslak kotası toplam hacmi sınırlar.
- Kaynak metni doğrulanmış belge, kalem eşitliği, teknik onay veya yayın değildir. Arayüz, içerik okuma, güvenilir kaynak doğrulaması, sunucu ayrıştırma/eşleştirme ve silme/saklama politikası açık; üretimde etkinleştirilmedi.
- Mevcut PostgreSQL CI zincirine sentetik rol, sahiplik, doğrudan erişim, tür, byte kotası, kontrol karakteri, tekrar, çapraz yönetici ve onay ayrımı senaryoları eklendi. Bu ortamda PostgreSQL yürütücüsü bulunmadığından yeni SQL testi çalıştırılmadı; aday CI ve gerçek Neon kabulü bekliyor. Üretim veya canlı test sitesi değiştirilmedi.

## 6 Aralık 2026 — Özel ihale taslağı oluşturma arayüzü

- b6d46b11 için dört Actions çalışması başarılı: 47345082964, 47345083092, 47345096469, 47345096473. Özgün UI akışlarında build-original ve support-access başarılı.
- CSV önizlemesinden açık kullanıcı işlemiyle yalnız başlık ve dört izinli kalem alanı özel taslak RPC'sine aktarılır. Sunucu makbuzu doğrulanır; aynı içerikle hata sonrası yeniden denemede istek kimliği korunur. Oturum kimliği istemci çağrısında kontrol edilir; gerçek yetki sunucudadır. Kaynak dosya, teknik tarif, onay, fiyat, paket ve yayın aktarılmaz.
- 18 sentetik JavaScript kontrolü başarılı; üç Node test senaryosu mevcut CI zincirine eklendi. Yerel git DNS erişimi yok; aday React derlemesi, Node CI, tarayıcı ve gerçek Neon kabulü henüz doğrulanmadı. Kaynak belge ve teknik tarif kalıcılığı, saklama/silme ve özgün fonksiyon eşitliği açık. Canlı sistemler değiştirilmedi.

## 4 Aralık 2026 — Özel ihale taslağı salt okunur arayüzü

- 914eab7 için dört CI başarılı: 47276007892, 47276007924, 47276013517, 47276013437.
- Özgün yönetici rotasına ayrı özel taslak listesi ve detay paneli bağlandı. Sunucu yanıtı alan kapsamı, kimlik, miktar, sıra ve bekleyen kontrol durumu açısından doğrulanır; eski paket/onay işlemlerine aktarılmaz. Oturum anahtarı değişince panel yeniden kurulur, eski asenkron cevaplar yok sayılır.
- Üç sentetik Node testi mevcut CI zincirine eklendi; bu çalışmada yerel Node yürütülmedi, yeni aday CI bekliyor. Taslak oluşturma ekranı, kaynak belge ve teknik tarif kalıcılığı, gerçek Neon Auth ve mobil kabul açık. Canlı sistemler değiştirilmedi.

## 4 Aralık 2026 — Özel ihale taslaklarını güvenli okuma

- a35bfe4 için dört Actions çalışması başarılı: 47275792949, 47275792862, 47275786217, 47275786252.
- Doğrulanmış, engellenmemiş yönetici yalnız kendi özel taslaklarının sınırlandırılmış listesini ve detayını okuyabilir. Başka yöneticinin taslağı, istek anahtarı ve oluşturan kimliği dönmez. İş kalemleri izinli alanlara indirgenir ve yalnız kontrol bekleyen taslak olarak gösterilir; herhangi bir onay veya yayın durumu değişmez.
- PostgreSQL sentetik testleri anonim/doğrudan erişim, üye, engelli/doğrulanmamış yönetici, çapraz yönetici erişimi, sıralama, limit, alan kapsamı ve değişmezliği kapsar. Yeni SQL yerelde yürütülmedi; aday CI bekliyor. Arayüz bağlantısı, gerçek Neon kabulü, kaynak belgenin özel depolanması ve doğrulanması, teknik tarif kaydı, düzenleme/silme ve özgün iki fonksiyonun tam eşitliği açık. Canlı sistemler değiştirilmedi.

## 4 Aralık 2026 — Özel ihale analiz taslağı sunucu altyapısı

- ea5c3f0 için dört Actions çalışması başarılı: 47275540989, 47275541016, 47275533995, 47275533990.
- Yeni özel RLS taslak tablosu ve doğrulanmış, engellenmemiş yöneticiye özel `admin_create_tender_analysis_draft` RPC'si eklendi. Yapılandırılmış cetvel kalemleri sunucuda tekrar doğrulanır; poz tekrarı, geçersiz miktar, ek onay/fiyat alanları reddedilir. Tüm kalemler sunucuda kontrol bekler. Global 500, yönetici başına 50 taslak sınırı ve kilit altında istek tekilleştirme vardır; farklı içerikle aynı istek reddedilir. Genel ihale kaydı, yayın, paket ve eşleştirme oluşturmaz.
- PostgreSQL sentetik yetki, alan kapsamı, miktar sınırı, tekrar ve çapraz hesap senaryoları mevcut CI zincirine eklendi. Bu ortamda SQL çalıştırılmadı; yeni adayın CI sonucu henüz doğrulanmadı. Kaynak dosya kanıtı, taslağı okuma ve düzenleme, tarayıcı bağlantısı, teknik şartname kaydı, silme/saklama politikası, gerçek Neon kabulü ve özgün iki fonksiyonun tam eşitliği açık. Üretim veya canlı test sitesi değiştirilmedi.

## 4 Aralık 2026 — Teknik şartname yerel poz eşleştirmesi

- 4454cf1 için dört Actions çalışması başarılı: 47275302891, 47275302890, 47275295288, 47275295261.
- CSV cetveline UTF-8 TXT teknik tarif önizlemesi eklendi. Açık poz başlıkları ve GASKİ.BO başlıkları benzersiz tam kodla eşleşir; tekrarlar, bulunamayan kodlar ve eksik tarifler açıkça listelenir. Türkçe İ/I normalleştirmesi belirsizlikte eşleşmeyi reddeder. Kaynak satırı korunur; bütün sonuçlar kontrol bekler, önceki onaylar değişmez. 1 MB, 200 tarif ve tarif başına 10.000 karakter sınırları vardır.
- 15 sentetik JavaScript kontrolü başarılı; dört Node test senaryosu eklendi. Yeni aday CI sonucu açık. Bu yalnız tarayıcı belleğinde önizlemedir, gerçek sunucu `linkTenderTechnicalDocument` işlevi veya kalıcı analiz değildir. Özel dosya saklama, sunucu kaynak eşleştirme ve teknik kabul açık. Üretim veya canlı test sitesi değiştirilmedi.

## 4 Aralık 2026 — İhale cetveli deterministik CSV ön analizi

- 44b8585 için dört Actions çalışması başarılı: 47275067216, 47275067194, 47275057972, 47275058062.
- Özgün yönetici ihale analiz rotasına yerel UTF-8 CSV önizlemesi eklendi. Açık sütun sözleşmesi, noktalı virgül/ondalık virgül ve virgül/nokta, tırnaklı alan, BOM/CRLF, poz tekrarları ve miktar sınırları doğrulanır. Geçersiz dosya kısmi başarılı sayılmaz. 1 MB/200 kalem sınırı vardır. Mevcut desteklenmeyen yükleme kartı korunmuş kaynak dosyası olarak depoda durur, bu rotada yerel önizleme gösterilir.
- 14 sentetik JavaScript kontrolü başarılı; dört Node test senaryosu eklendi. Yeni aday CI sonucu açık. Bu yalnız yerel ön analizdir: dosya aktarımı, kalıcı analiz, `analyzeTenderDocument` ve `linkTenderTechnicalDocument` sunucu eşitliği, paketler ve teknik onay tamamlanmadı. Üretim veya canlı test sitesi değiştirilmedi.

## 4 Aralık 2026 — Firma doğrulama başvurusu bağımsız RPC bağlantısı

- cc38930 için dört Actions çalışması başarılı: 47274854036, 47274854093, 47274844131, 47274844190.
- Özgün `submitCompanyVerification` çağrısı, sahiplik ve sunucu belge kanıtı kontrolü yapan `submit_company_verification` RPC'sine bağlandı. Özet adımı eski CompanyDocument listesinden değil yalnız açık başvuru makbuzu RPC'sinden beslenir. Firma kayıt güncellemesinde sunucunun döndürdüğü güncel kayıt kullanılır. Eksik/geri çekilmiş kanıt onay sayılmaz; hata, boş liste ve gerçek makbuz ayrılır. Başvuru kaydı yayın veya doğrulanmış firma statüsü değildir.
- 13 sentetik JavaScript kontrolü başarılı; beş Node test senaryosu CI'ya eklendi. Yeni aday CI sonucu henüz doğrulanmadı. Zararlı içerik taraması, gerçek özel dosya aktarımı ve inceleme, gerçek Neon Auth, mobil uçtan uca kabul ve diğer işlevler açık. Üretim veya canlı test sitesi değiştirilmedi.

## 4 Aralık 2026 — Firma sahibinin özel belge durum ekranı

- b11be18 için dört Actions çalışması başarılı: 47273748711, 47273748644, 47273741350, 47273741474. Ayrı, bağlantısız statik Faz 2 test sitesi aynı SHA ile Render'da live; üretim API/Auth/Neon bağlantıları kapalıdır.
- Firma kayıt sihirbazının belge adımı, eski desteklenmeyen Base44 yükleme/bağlantı düğmeleri yerine sahiplik korumalı karantina listesini ve açık onaylı geri çekme RPC'sini kullanır. Hatalı veya başka firmaya ait cevap reddedilir, yalnız gerekli meta veri gösterilir, eski makbuzla değiştirme yapılamaz. Karantina kaydı belge onayı veya tamamlanmış başvuru sayılmaz.
- On sentetik JavaScript kontrolü başarılı; dört Node test senaryosu eklendi. Aday CI, gerçek oturum/mobil tarayıcı kabulü, zararlı içerik taraması, yükleme/indirme ve kanıt aktarımı açık. Özet adımındaki eski belge/başvuru akışı ayrıca uyarlanmalıdır. Üretim veya canlı test sitesi bu commit ile değiştirilmedi.

## 4 Aralık 2026 — Yönetici özel belge karantina kuyruğu

- 84c56da için dört Actions çalışması başarılı: 47273463478, 47273463550, 47273458048, 47273458110; PostgreSQL geri çekme ve sahiplik testleri ile React derlemesi başarılı.
- Yalnız doğrulanmış, engellenmemiş ve sunucu tarafından yönetici olarak tanınan oturum, karantina iş yükünün sınırlandırılmış özetini okuyabilir. Demo/eski, başka yükleyici, engellenmiş/doğrulanmamış sahip ve kanıta aktarılmış kayıtlar dışarıda kalır. Dosya içeriği, iletişim ve yükleyici kimliği dönmez. Firma doğrulama ekranına ayrı salt okunur panel ve hata/boş durumları eklendi.
- Dokuz sentetik JavaScript kontrolü bu çalıştırmada başarılı; üç Node testi ve PostgreSQL yetki, alan kapsamı, sıralama, limit ve değişmezlik senaryoları mevcut CI zincirine eklendi. Yeni adayın CI sonucu henüz doğrulanmadı. Zararlı içerik taraması, denetimli indirme/inceleme, kanıt aktarımı, dosya yükleme ekranı, global kota ve gerçek Neon kabulü açık. Üretime uygulanmadı.

## 4 Aralık 2026 — Özel belge karantina durumunu listeleme ve geri çekme

- 77e7386 için dört Actions çalışması başarılı: 47273259029, 47273259027, 47273250968, 47273251134. PostgreSQL karantina testleri ve özgün arayüz derleme akışı başarılı.
- Doğrulanmış, engellenmemiş firma sahibi yalnız kendi karantina yüklemelerinin sınırlı meta verisini okuyabilir. İçerik, bağlantı ve diğer yükleyicinin kaydı dönmez. Belge kanıtı veya firma onayı oluşmaz.
- Belirli yükleme kimliği ile geri çekme, mevcut yükleme kilit sırasını korur; içerik özel tablodan silinir, içeriksiz özel işlem makbuzu tutulur. Eski makbuz yeni yüklemeyi silemez; tekrar güvenlidir. Kanıt kaydına bağlanmış dosya reddedilir. Gelecekteki güvenilir tarama/kanıt aktarımı aynı kilitleri kullanmalıdır.
- PostgreSQL CI zincirine anonim/doğrudan erişim, engelli ve başka kullanıcı, demo/eski, farklı firma/yükleyici, sınırlı yanıt, boş liste, kanıt koruma, fiziksel satır silme ve eski makbuz/yeniden yükleme sentetik testleri eklendi. Bu adayın test sonucu henüz doğrulanmadı. Tarayıcı bağlantısı, zararlı içerik taraması, denetimli indirme, global kota/istek sınırı, makbuz ve yedeklerin saklama/silme politikası ve gerçek Neon kabulü açık. Üretime uygulanmadı.

## 4 Aralık 2026 — Firma belgesi özel ikili karantinası

- 7008c8b için dört Actions çalışması başarılı: 47272941601, 47272941641, 47272934168, 47272934148; özgün React derleme ve PostgreSQL işleri başarılı.
- Yeni aday migrasyonu, doğrulanmış ve engellenmemiş firma sahibinin kendi demo/eski olmayan firmasına sınırlı PDF/PNG/JPEG/WEBP ikili dosya saklama RPC'si ve özel RLS tablosu ekler. Dosya başına 10 MiB, hesap başına 21 kayıt ve 40 MiB aday sınırı; eşzamanlı hesap kotası kilidi, tekrar tekilleştirme ve sessiz değiştirme yasağı. Dosya adı, URL, içerik ve depolama bilgisi yanıtta dönmez; içerik özel tabloda kalır.
- Dosya imza kontrolü yalnız ön filtredir. Karantinadaki dosya doğrulanmış kanıt değildir ve başvuru/şirket onayı, SGK/İSG, yayın ya da belge görüntüleme yetkisi vermez. Tarayıcı bağlantısı açılmadı. Zararlı içerik taraması, denetimli geri çekme/değiştirme, indirme, global depolama/istek sınırları, saklama/silme politikası ve gerçek Neon Auth kabulü açık; üretimde etkinleştirilmemelidir.
- Mevcut PostgreSQL 17 CI zincirine anonim/doğrudan erişim, sahiplik, engelli/doğrulanmamış üye, demo/eski kayıt, biçim/boyut, tekrar, dört imza türü, kayıt kotası ve kanıt/onay ayrımı sentetik testleri eklendi. Bu ortamda PostgreSQL çalıştırıcısı bulunmadığı için yeni adayın SQL testleri henüz yürütülmedi; CI sonucu bekleniyor. Üretime uygulanmadı.

## 4 Aralık 2026 — Yönetici firma doğrulama kuyruğunun arayüz bağlantısı

- 06d67b5 için dört Actions çalışması başarılı: 46959055286, 46959055264, 46959040363, 46959040424. 46959055286 içindeki support-access ve build-original işleri başarılı; önceki PostgreSQL düzeltmesi doğrulandı.
- Özgün firma doğrulama rotası, genel Company/CompanyDocument sorguları ve doğrulanmamış yazma paneli yerine yalnız sunucu yetkili `admin_company_verification_queue` RPC'sine bağlandı. Mevcut sayfa yerleşimi korundu; açık başvuru özeti ve belge kayıt durumları gösterilir. Dosya içeriği, onay, doğrulama, yayınlama veya depolama erişimi açılmadı.
- Yanıt sözleşmesi izinli alanlara indirgenir; hatalı/boş yanıt ayrılır; eksik veya geri çekilmiş belge hazır sayılmaz. Oturum değişiminde eski kuyruk bileşeni kaldırılır. Başarısız sorgu boş başarı olarak gösterilmez.
- Saf normalizasyon ve RPC yönlendirmesi için bu çalıştırmada dokuz sentetik JavaScript kontrolü başarılı. CI için dört Node test senaryosu eklendi; yeni adayın Node testleri, React derlemesi ve tarayıcı kabulü henüz doğrulanmadı. Gerçek Neon Auth, özel belge depolaması, inceleme/onay, mobil uçtan uca kabul açık. Üretime uygulanmadı.

## 2 Aralık 2026 — Faz 2 CI tetikleyicisi

- 89d81d8 genel push CI (46955567112) başarılı; özgün UI/PostgreSQL akışı bu SHA için listelenmedi. Geliştirme dalı özgün önizleme workflow push filtresine eklendi; mevcut PR ve diğer dal filtreleri korundu. Test adımları ve izinler değişmedi. Yeni adayın PostgreSQL sonucu bekleniyor; üretim değişmedi.

## 2 Aralık 2026 — Doğrulama durum testi CI düzeltmesi

- 018a442 adayında PostgreSQL 17 `support-access` işi başarısız oldu (46955253949, job 143727617343): `company_verification_intake.sql:102`, `DO $ BEGIN` geçersiz SQL ayırıcı. Yeni dört sentetik DO bloğunun sekiz tek dolar ayırıcısı çift dolar olarak düzeltildi. Hiçbir yetki kontrolü, assertion veya test senaryosu kaldırılmadı. Migrasyonun kendisi CI logunda başarıyla oluşturulmuştu.
- Düzeltme adayı CI sonucu henüz doğrulanmadı; gerçek Neon ortamına uygulanmadı.

## 2 Aralık 2026 — Firma sahibinin özel başvuru durumunu okuması

- Önceki aday 8426060 için üç Actions çalışması başarılı (46952915697, 46952915780, 46952893078).
- `my_company_verification_status` salt okunur RPC ve Neon adaptör çağrısı eklendi. Yalnız e-postası doğrulanmış, engellenmemiş firma sahibi kendi açık başvuru referansını ve üç zorunlu belgenin güncel durumunu okuyabilir. Örnek/eski kayıt, başka kullanıcı, belge kimliği ve depolama anahtarı kapsam dışıdır. Açık başvuru yoksa ayrı durum döner; firma onayı ve yayın statüsü değiştirilmez.
- Mevcut CI zincirindeki `company_verification_intake.sql` içine anonim/başka kullanıcı/engelli hesap, demo/eski kayıt, açık başvuru yok, doğru belge durumu, geri çekilmiş belge ve alan sızıntısı senaryoları eklendi. Bu çalıştırmada yerel PostgreSQL ve doğrudan git ağ erişimi yok; yeni adayın SQL, derleme ve CI sonucu henüz doğrulanmadı.
- Özel dosya depolama, yükleme/okuma, inceleme ekranı, gerçek Neon Auth ve uçtan uca kabul açık; üretime uygulanmadı. Adaptör çağrısı henüz bir ekranı etkinleştirmez.

## 2 Aralık 2026 — Firma doğrulama başvurusu: sunucu temeli

- `submit_company_verification` yalnız doğrulanmış firma sahibini kabul eder. Firma profili, üretim kabiliyeti ve üç zorunlu belge sunucu tarafında kontrol edilir. Belge kanıtı yalnızca özel kayıt tablosundan alınır; istemcinin gönderdiği bağlantı ya da metin belge yerine geçmez.
- Başvuru özel kuyruğa alınır, firma otomatik olarak doğrulanmaz veya yayımlanmaz. Tekrarlanan başvuru aynı takip kaydını döndürür. Üye rolünün belge ve kuyruk tablolarına doğrudan erişimi yoktur.
- Gömülü PostgreSQL ile sentetik kabul testleri geçti: eksik ve reddedilmiş belge, başka kullanıcıya ait belge, yetkisiz başvuru, tekrar ve yayımlamama. Test, mevcut firma senaryosuna eklenmiştir.
- Ayrı, salt okunur yönetici kuyruğu sunucuda doğrulanmış ve engellenmemiş yönetici rolünü zorunlu kılar. Sadece başvuru özeti ve belge türü/durumu döner; vergi, iletişim, kimlik ve depolama anahtarları dönmez. Üye, doğrulanmamış/engellenmiş yönetici ve yanıt kapsamı testleri yerelde geçti.
- Özel dosya yükleme/okuma, güvenilir depolama kaydı, yönetici inceleme ekranı ve gerçek Neon kabul testi henüz bağlı değil. Bu değişiklik kullanıcıya belge yükleme veya tamamlanmış doğrulama sözü vermez. Mevcut ön yüz yolu bu aşamada açılmadı.

## 2 Aralık 2026 — İhale aboneliğini askıya alma ve iptal

- İhale Bildirimleri yönetici panelinde, firma adı ve abonelik durumu üzerinden açık onayla askıya alma ve iptal işlemleri eklendi. Sunucu yalnızca e-postası doğrulanmış, engellenmemiş yöneticilere izin verir. İşlem ödeme kaydını silmez, iade başlatmaz ve pasif abonelik yeni eşleşmelere hak kazandırmaz.
- Yerel gömülü PostgreSQL üzerinde sentetik testler geçti: üye ve doğrulanmamış yönetici reddi, anonim erişim reddi, tekrarlanan işlemin güvenli olması, belge referansının korunması ve eşleşmeye uygunluğun kalkması. CI aynı test dosyasını PostgreSQL 17 üzerinde çalıştırır.
- Gerçek Neon ve canlı Render üzerinde bu değişiklik uygulanmadı; canlı yetki doğrulaması ayrıdır.

## 1 Aralık 2026 — Özgün React önizlemesinin kurulum doğrulaması

- Android Faz 2 yedeğinden 21 takip edilen dosyanın değişiklikleri ve 11 yeni kaynak/test dosyası `phase2/phone-recovery` dalına geri yüklendi. Birleştirme sırasında kurtarılan ticari hizmetler sayfası ve ilk hizmet formundaki yönlendirme düzeltmesi korundu.
- Birleşik sürümde 51 frontend ve 13 Python testi geçti, Vite derlemesi tamamlandı. Mobil boyutlu Chromium'da kurtarılan ticari formdan onaylı örnek talep yerel FastAPI ve SQLite üzerinden doğrulandı. Takip numarası ekrandaki değerle eşleşti.
- PostgreSQL 17 üzerinde destek yetkileri doğrulandı. Doğrulanmış üye kendi talebini açıp okuyabiliyor, diğer üye kaydı göremiyor ve yönetici güncellemesi tek olay kaydı oluşturuyor. Anonim erişim, eksik yönetici rolü ve doğrulanmamış e-posta senaryoları da sınandı. Test, Neon kimlik işlevlerini yerel örneklerle temsil ediyor ve özgün önizleme CI akışına eklendi.
- Mobil boyutlu Chromium testi parola sıfırlama isteğini, bağlantıdaki belirtecin adres çubuğundan temizlenmesini, parola eşleşme kontrolünü, girişe dönüşü ve süresi dolmuş bağlantıdan yeni istek açılmasını doğruluyor. Test yerel bir kimlik servisi yanıtı kullanıyor. Gerçek Neon e-posta teslimi ve hesap akışı ayrıca doğrulanacak.
- İlk satış ileti taslağındaki pilot hizmet bağlantısı bağımsız Atlas adresine geçirildi.
- React'in ortak API adresi yerel geliştirmede yapılandırılabiliyor. Chromium testi ticari formu Vite üzerinden gerçek yerel FastAPI'ye gönderiyor ve aynı takip numarasının SQLite'ta tek satır olarak kaydedildiğini doğruluyor.

### Özgün 13 işlevin kod envanteri

| Özgün işlev | Mevcut bağımsız karşılık veya kalan iş |
| --- | --- |
| `industryGuide` | Kurtarma dalında `/api/industry-guide` ve React bileşeni var. Yerel testleri geçiyor. |
| `submitServiceInquiry` | `/api/inquiries` ve ticari form var. Yerel SQLite ile tarayıcıdan doğrulandı. |
| `submitSupportTicket` | `submit_my_support_ticket` RPC'si destek formuna bağlı. Destek erişimi PostgreSQL üzerinde sınandı. |
| `inviteCompanyMember` | `invite_company_member` RPC uyarlaması var. PostgreSQL 17 örnek hesaplarıyla sahip daveti, e-posta eşleştirmesi, kabul ve yeniden kabul sınandı. Gerçek Neon oturumları ve tarayıcı akışı bekliyor. |
| `decideOffer` | `decide_work_request_offer` RPC uyarlaması var. Teklif taraflarıyla uçtan uca doğrulama bekliyor. |
| `listPublishedTenders` | React bağımsız Render API'sindeki `/api/tenders` yolunu kullanıyor. Kurtarma dalında PostgreSQL 17 ve örnek yayın görünümüyle API çıktısı, sıralama ve özel alanların dışarıda kalması sınanıyor. GitHub Actions aynı testi çalıştırıyor. |
| `publicCaptchaConfig` | React bağımsız Render API'sindeki `/api/captcha-config` yolunu kullanıyor. `main` dalındaki yapılandırma yanıtı ve testi kurtarma dalına aktarıldı. |
| `notifyOfferSubmission` | Özgün fonksiyon ile üretim Neon `submit_work_request_offer` tanımı salt okunur karşılaştırıldı: teklif kaydı ve işveren bildirimi aynı işlemde oluşturuluyor. Ayrı bildirim çağrısı eklenmemeli. Tekrar ve sahiplik testleri açık. |
| `analyzeTenderDocument` | Arayüz çağrısı var. Uyarlayıcı bu adı desteklemiyor. |
| `linkTenderTechnicalDocument` | Arayüz çağrısı var. Uyarlayıcı bu adı desteklemiyor. |
| `submitCompanyVerification` | Arayüz çağrısı var. Uyarlayıcı bu adı desteklemiyor. |
| `tenderMatches` | Python referans kuralları ve testleri ile Neon aday RPC ve React çağrısı var. Üye/önizleme/tekilleştirilmiş uygulama içi bildirim CI testi eklendi; sonucu bekliyor. Yönetici abonelik yönetimi, firma tercih güncellemesi ve gerçek Neon tarayıcı akışı açık. |
| `verifiedPartnerDirectory` | React ekranı bağımsız, salt okunur Neon RPC’sine bağlandı. PostgreSQL 17 testi onay, paylaşım izni, demo ve eski kayıt filtrelerini ve özel alanların dışarıda kalmasını doğruladı. Neon dağıtımında gerçek roller ve özgün sözleşme doğrulanacak. |

İhale panosu, başarılı API yanıtını işlerken artık kapsam dışındaki bir değişkene başvurmuyor. Mobil tarayıcı testi örnek ilanın görüntülenmesini ve “Fırsatları incele” düğmesinin rotayı korumasını doğruluyor.

İlan kartındaki “Bu iş için çözüm araştır” bağlantısı teklif formuna odaklanıyor. Mobil tarayıcı testi örnek EKAP numarasının açıklamaya yerleştiğini ve onaydan sonra SQLite kaydında korunduğunu denetliyor.

Envanter, depodaki çağrı ve uygulama yollarına dayanır. Özgün ZIP ile sözleşme karşılaştırması, gerçek Neon oturumları ve kalan PostgreSQL yetki sınamaları açık.

- GitHub'daki `base44-original-preview` dalının `d6c44fa` sürümüyle çalışıldı. Telefondaki `recovery/original-ui-parity` değişikliklerinin bu sürümle birleştirilmesi bekliyor.
- Linux'ta Node.js 22.23.5 ve npm 10.9.11 ile temiz `npm install`, üretilen ilk kilit dosyasını okuyan `npm ci` ise `jiti` sürüm uyuşmazlığıyla sonuçlandı. `jiti@2.7.0` geliştirme bağımlılığı olarak açıkça sabitlenince kilitli kurulum geçti.
- Kilitli kurulum sonrasında 27 frontend testi ve Vite derlemesi geçti. Önizleme dalının 9 Python testi yerel SQLite ile geçti. Neon Auth SDK yüzeyi test edildi. Gerçek oturum açma ve mobil tarayıcı akışları ayrıca doğrulanacak.
- Neon Auth beta bağımlılık zincirindeki `better-call` uyumluluk uyarısı sürüyor. Telefonda görülen `Invalid Version` hatasının nedeni telefon yedeğindeki dosyalarla araştırılacak.
- Özgün arayüzün GitHub Actions akışı kilitli kurulum, test ve derleme için güncellendi.
- Ticari hizmetlerdeki form bağlantıları önizleme dalının hash tabanlı rotalarına uyarlandı. Mobil boyutlu Chromium'da onay sonrası örnek teknik değerlendirme talebi yerel FastAPI'ye gönderildi. SQLite'ta tek kayıt oluştu ve referans ekrandaki değerle eşleşti. İlk hizmet sayfasında form bağlantısı ve doğrudan form adresi de doğrulandı.

This is an additive feature release on the standalone Render/Neon pilot. It does **not** migrate the original Base44 authentication, private business records, tenders, historical user accounts, or original jobs.

Included:
- Worker / team / company contact-interest form; no password or uploaded certificates.
- Private Neon applications table with default pending status and required consent.
- Moderated public project read-only API and board, empty until independently verified listings are approved.
- Browser-only safe DOM rendering (`textContent`), not HTML string injection.
- Public site login and unapproved directory listings remain disabled.
- SQL `002` migration is additive, never deletes Base44/Atlas Earth data.
- Running service identity `atlas_pilot_api` has read/insert access to applications and **read-only** access to project listings.

Known next phase:
- Document full KVKK notice, controller/operator identity, retention and deletion rights.
- Add authenticated account creation with role-based access controls, verified company/worker identity and safe profile editing.
- Migrate original Base44 data *privately* after field mapping, deduplication and consent/provenance review.
- Set up a moderation dashboard, immutable audit log, and production-grade rate limiting before scaling onboarding.

### Özgün ekranlar ve erişim

Depoda devir notundaki 43 ekranın kaynak dosyası var. 41 ekrana rota tanımlı. Bu tablo rota erişimini gösterir. İşlev ve veri eşitliği ayrı doğrulama gerektirir.

| Ekran | Rota | Erişim |
| --- | --- | --- |
| `Admin` | `/yonetim` | Yönetici |
| `CommercialDesk` | `/ticari-talepler` | Yönetici |
| `CommercialServices` | `/hizmetler` | Herkese açık |
| `Companies` | `/firmalar` | Üye |
| `CompanyOnboarding` | `/firma-kayit` | Üye |
| `CompanyVerification` | `/firma-dogrulama` | Yönetici |
| `Dashboard` | `/` | Üye |
| `Documents` | `/belgeler` | Üye |
| `EfficiencyPilotDesk` | `/verimlilik-pilotu` | Yönetici |
| `FirstPaidService` | `/ilk-hizmet` | Herkese açık |
| `FlexibleEarnings` | `/esnek-kazanc` | Herkese açık |
| `FlexibleWorkPilotDesk` | `/esnek-gorev-pilotu` | Yönetici |
| `ForgotPassword` | `/forgot-password` | Hesap akışı |
| `HowItWorks` | `/nasil-calisir` | Herkese açık |
| `IndustrialMatching` | `/eslestirme` | Yönetici |
| `LegalReadiness` | `/lansman-hazirlik` | Yönetici |
| `Login` | `/login` | Hesap akışı |
| `Mfa` | — | Bağımsız kimlik akışı bekliyor |
| `Notifications` | `/bildirimler` | Üye |
| `OAuthConsent` | — | Bağımsız kimlik akışı bekliyor |
| `Offers` | `/teklifler` | Üye |
| `PrivacyNotice` | `/gizlilik` | Herkese açık |
| `ProjectDetail` | `/projeler/:id` | Üye |
| `ProjectLifecycle` | `/proje-merkezi` | Yönetici |
| `ProjectSolutions` | `/cozumler` | Herkese açık |
| `Projects` | `/projeler` | Üye |
| `Register` | `/register` | Hesap akışı |
| `Reports` | `/raporlar` | Yönetici |
| `ResetPassword` | `/reset-password` | Hesap akışı |
| `SecureServiceInquiry` | `/guvenli-talep` | Üye |
| `SecurityCenter` | `/guvenlik-merkezi` | Yönetici |
| `SupportDesk` | `/destek-merkezi` | Yönetici |
| `SupportHub` | `/destek` | Herkese açık |
| `TeamPool` | `/ekip-havuzu` | Üye |
| `TenderAlerts` | `/ihale-bildirimleri` | Üye |
| `TenderAnalysisEngine` | `/ihale-analizi` | Yönetici |
| `TenderBoard` | `/ihaleler` | Herkese açık |
| `TenderModeration` | `/ihale-yayinlari` | Yönetici |
| `VerifiedNetwork` | `/dogrulanmis-ag` | Üye |
| `WhatsAppSetup` | `/whatsapp-kurulum` | Yönetici |
| `WorkRequests` | `/is-talepleri` | Üye |
| `WorkerProtectionDesk` | `/calisan-koruma` | Yönetici |
| `WorkerRights` | `/calisan-haklari` | Herkese açık |

MFA ve OAuth onayı kaynakları eski hizmet sözleşmelerini çağırıyor. Neon kimlik akışına uyarlanana kadar bu ekranların rotaları kapalı.

### Özgün veri modellerinin bağımsız bağlantıları

Bu tablo arayüzdeki doğrudan `base44.entities` çağrılarına ve bağımsız adaptörün izin verdiği işlemlere dayanır. Alan, ilişki, sahiplik ve geçmiş kayıtların doğrulanması özgün şema ve hedef veritabanı karşılaştırması gerektirir.

| Model | Doğrudan arayüz işlemleri | Bağımsız bağlantı |
| --- | --- | --- |
| `AssistantUsage` | — | Doğrudan arayüz çağrısı bulunmadı. Özgün sözleşme ve bağımsız karşılık doğrulanacak. |
| `B2BProspect` | list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `Certificate` | create, filter | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `Company` | aggregate, count, create, filter, list, update | Sahipli JSONB kayıt oluşturma/güncelleme yolu var. Model eşitliği açık. |
| `CompanyDocument` | create, delete, filter, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `CompanyMember` | filter | Neon üyelik RPC’leri. PostgreSQL davet, kabul ve sahip erişimi testi var. |
| `EfficiencyPilot` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `FlexibleWorkPilot` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `IntegrationSetting` | list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `LaunchComplianceTask` | list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `Notification` | create, filter, update, updateMany | Sahipli okuma ve okundu işareti için RPC var. Tekil ve toplu güncellemede başka kullanıcı, demo ve eski kayıt ayrımı PostgreSQL testini geçti. Genel bildirim oluşturma açık. |
| `Offer` | aggregate, count, create, filter, list | Sahipli kayıt erişimi ve teklif RPC’leri. Gerçek karşı tarafla akış doğrulanacak. |
| `OpportunityTask` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `PilotQualification` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `Project` | aggregate, count, create, filter, update | Sahipli JSONB kayıt oluşturma/güncelleme yolu var. Model eşitliği açık. |
| `ProjectOpportunity` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `Region` | create, list | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `RevenuePilotQuote` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `SecurityAuditEvent` | — | Doğrudan arayüz çağrısı bulunmadı. Özgün sözleşme ve bağımsız karşılık doğrulanacak. |
| `ServiceInquiry` | create, list, update | Halka açık ticari talep ayrı FastAPI tablosuna yazıyor. Özgün yönetim işlemleri açık. |
| `SupportTicket` | list, update | Destek gönderimi ve yönetici RPC’leri. Yerel yetki testi var. |
| `Team` | filter | Sahipli JSONB kayıt oluşturma/güncelleme yolu var. Model eşitliği açık. |
| `TenderAlertDelivery` | — | Doğrudan arayüz çağrısı bulunmadı. Özgün sözleşme ve bağımsız karşılık doğrulanacak. |
| `TenderAlertSubscription` | create, list | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `TenderAnalysis` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `TenderTechnicalClause` | filter | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `TenderWorkItem` | count, filter, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `TenderWorkPackage` | count, create, filter, get, update, updateMany | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `WorkRequest` | count, create, filter | Sahipli JSONB kayıt oluşturma/güncelleme yolu var. Model eşitliği açık. |
| `WorkerProfile` | count, create, filter, update | Sahipli JSONB kayıt oluşturma/güncelleme yolu var. Model eşitliği açık. |
| `WorkerProtectionReview` | create, list, update | Genel okuma adaptörü var. Bu model için yönetim/yazma akışı doğrulanmadı. |
| `User` | — | Neon Auth oturum ve hesap istemcisi. Özgün hesap eşleştirmesi açık. |

### 1 Aralık 2026 — İhale eşleştirme kural motoru

- Özgün tenderMatches kaynağı ve Company, TenderAlertSubscription, ProjectOpportunity şemaları salt okunur incelendi.
- Saf kural motoru 11 yerel test ve 24 alt test ile doğrulandı. Bilinmeyen doğrulama durumları ve demo işaretleri kapalı davranır. Eksik şehir eşleşme puanı oluşturmaz.
- Bu commit yeni bir HTTP/RPC ucu açmaz ve üretim verisine yazmaz. Sunucu tarafından doğrulanmış veri erişimi, bildirim tekilleştirme, yönetici ve üye akışı ile tarayıcı testleri tamamlanmadan işlev tam sayılmaz.
- Faz 2 kapanmadı. Gerçek Neon Auth, kaynak/hedef şema eşitliği, kalan işlevler ve release/rollback kabulü açık.

### Teklif ve bildirim aday migrasyonu

- Mevcut üretim Neon teklif RPC tanımları salt okunur alındı ve aday dalda sürüm kontrolüne eklendi. Bireysel/ekip teklifinde yetkisiz firma kimliği reddedilir; tekrar kısa listeye alma bildirim ve olay çoğaltmaz; yasaklı teklif sahibi karar bildirimine uygun sayılmaz. İşçi koruma koşulları tamamlanmadan kabul engeli korunur.
- Sentetik PostgreSQL senaryoları: doğrulanmamış hesap, kendi işine teklif, başkasının firmasını kullanma, tekrar teklif, yetkisiz karar, kabul engeli, kısa liste tekrarı, ret ve doğru bildirim alıcısı. Aday commit 81063fa üzerinde GitHub Actions PostgreSQL, frontend ve backend işleri başarılı (46737027486 ve 46737027059). Üretime SQL uygulanmadı.

### İhale eşleştirme aday RPC

- Yetkili üye yalnız kendi doğrulanmış ve aboneliği geçerli firmalarının eşleşmelerini alabilir; yönetici önizlemesi salt okunur. İlanlar yayımlanmış görünümden, doğrulanmış durumdan ve geçerli tarihten süzülür; özel alanlar taşınmaz.
- Onaylı yönetici gönderimi yalnız uygulama içidir. Teslim anahtarı benzersiz indeksi ve tek işlemde bildirim kaydı tekrar gönderimini engellemek için tasarlandı. CI PostgreSQL sentetik veri testi ekli; üretime uygulanmadı.
- Kalan: aboneliklerin yönetici RPC ile kaydı/sona ermesi, firma sahiplerinin tercih yönetimi, rol ve gerçek tarayıcı akışı. Bu commit tam modül kabulü değildir.

### 2 Aralık 2026 — Abonelik yönetimi aday adımı

- 7e0b36d için üç CI çalışması başarılı: 46737917604, 46737917580, 46737900682. İhale eşleştirme PostgreSQL testi geçti.
- Yönetici abonelik listeleme ve belgeli ödeme beyanıyla aktivasyon RPC'si eklendi; özgün ekran doğrudan genel CRUD yerine bu RPC'yi çağırıyor. Firma satır kilidi tekrar aktivasyonu engeller; tarih, rol ve ödeme beyanı sunucuda kontrol edilir. Gerçek tahsilat veya ödeme entegrasyonu yapılmaz.
- Sentetik PostgreSQL testleri ve 230591c için üç CI çalışması başarılı (46749749707, 46749749680, 46749736243). Firma tercihleri, iptal/askıya alma, gerçek Neon Auth ve tarayıcı kabulü açık. Üretime uygulanmadı.

### 2 Aralık 2026 — Firma ihale bildirim tercihleri

- Özgün Company şemasındaki tender_alert_opt_in ve tender_alert_interest_sectors alanları bağımsız, firma sahibiyle sınırlı RPC ve ihale bildirimleri ekranından düzenlenebilir hale getirildi. Yalnız tercih alanları değişir; ödeme, rol ve firma doğrulaması değişmez. Tercihini kapatan firma eşleşmeden çıkar.
- Anonim, doğrulanmamış, diğer sahip, demo, geçersiz veri, tekrar eden sektör, izinli alanlar ve vazgeçme senaryoları PostgreSQL CI testine eklendi. Aday commit CI sonucu bekleniyor.
- Aboneliği askıya alma/iptal, özel belge yönetimi, firma doğrulaması, ihale analiz fonksiyonları, gerçek Neon Auth ve 43 ekranın tam kabulü açık. Üretime uygulanmadı.

# Atlas Endüstri Ağı — independent network phase 2

## 1 Aralık 2026 — Özgün React önizlemesinin kurulum doğrulaması

- Android Faz 2 yedeğinden 21 takip edilen dosyanın değişiklikleri ve 11 yeni kaynak/test dosyası `phase2/phone-recovery` dalına geri yüklendi. Birleştirme sırasında kurtarılan ticari hizmetler sayfası ve ilk hizmet formundaki yönlendirme düzeltmesi korundu.
- Birleşik sürümde 51 frontend ve 13 Python testi geçti, Vite derlemesi tamamlandı. Mobil boyutlu Chromium'da kurtarılan ticari formdan onaylı örnek talep yerel FastAPI ve SQLite üzerinden doğrulandı. Takip numarası ekrandaki değerle eşleşti.
- PostgreSQL 17 üzerinde destek yetkileri doğrulandı. Doğrulanmış üye kendi talebini açıp okuyabiliyor, diğer üye kaydı göremiyor ve yönetici güncellemesi tek olay kaydı oluşturuyor. Anonim erişim, eksik yönetici rolü ve doğrulanmamış e-posta senaryoları da sınandı. Test, Neon kimlik işlevlerini yerel örneklerle temsil ediyor ve özgün önizleme CI akışına eklendi.
- Sırada özgün arşivle kaynak eşitliği, gerçek oturum ve parola sıfırlama, diğer PostgreSQL yetki senaryoları ve kalan Base44 işlevlerinin envanteri var.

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

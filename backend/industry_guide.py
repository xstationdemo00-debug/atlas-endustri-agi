"""Independent deterministic Turkish B2B process router for Atlas Endüstri Ağı.

Replaces Base44's `industryGuide` cloud function without external paid LLM APIs,
database secrets, or client-trusted admin roles.
"""
from __future__ import annotations

import re
from dataclasses import dataclass

_CONTROL_CHARS = re.compile(r"[\u0000-\u001f\u007f]")
MAX_MESSAGE_LENGTH = 650


@dataclass(frozen=True)
class GuideRule:
    keywords: tuple[str, ...]
    answer: str
    link: str
    label: str
    mode: str = "workflow"


RULES: tuple[GuideRule, ...] = (
    GuideRule(
        keywords=("işçi hak", "çalışan hak", "yevmiye sözleş", "maaş sözleş", "sgk güvenc", "sözleşme güven", "emekçi"),
        answer=(
            "Atlas'ın çalışan koruma ilkeleri maaşlı veya yevmiyeli tüm gerçek iş ilişkilerinde "
            "işveren, ücret, SGK, mesai, İSG, yazılı sözleşme ve itiraz hakkı kontrolü öngörür. "
            "Gerçek işçi temini/yerleştirme için İŞKUR yetkisi gerekir. "
            "İhlal şüphesini Destek Merkezi üzerinden ayrıca bildirebilirsiniz."
        ),
        link="/calisan-haklari",
        label="Çalışan hakları",
    ),
    GuideRule(
        keywords=("whatsapp", "wa destek", "wp destek"),
        answer=(
            "WhatsApp Business API entegrasyonumuz henüz bağlanmadı. İşletmeye ait telefon numarası, "
            "Meta hesabı, webhook ve KVKK kontrolleri gerekiyor. Bu sırada Atlas Asistan üzerinden "
            "sorularınızı yöneltebilir veya Destek Merkezi'nden takip numaralı destek talebi açabilirsiniz."
        ),
        link="/destek",
        label="Aktif destek merkezine git",
    ),
    GuideRule(
        keywords=("ücretli ihale bildir", "ihale eşleştir", "ihale abon", "ihale üyeli", "ihaleleri bana bildir"),
        answer=(
            "Ücretli ihale eşleştirmesi, yalnızca gerçek doğrulanmış ve bildirim tercihi açık firmalarda, "
            "tahsilatı belgelenmiş aktif üyelikten sonra kullanılabilir. "
            "Teknik kabiliyet benzerliği ihale katılım yeterliği değildir."
        ),
        link="/ihale-bildirimleri",
        label="İhale eşleştirmelerim",
    ),
    GuideRule(
        keywords=("ihale ilan", "ihaleleri göster", "açık ihale", "ihale fırsat", "hangi ihale", "ihale list", "yeni ihaleler", "kamu ihale ilan", "devlet ihale", "belediye ihale"),
        answer=(
            "Atlas Endüstri Ağı kamu ve uluslararası kaynaklardan sanayiyle ilgili ihale/proje fırsatlarını "
            "ön araştırma panosunda gösterir. Sektöre, bölgeye ve ihale tarihine göre filtreleyebilir, "
            "İKN ile resmî EKAP duyurusuna geçebilirsiniz. Liste canlı ihale durumu değildir; son tarih, iptal, "
            "zeyilname ve katılım şartlarını resmî kaynaktan yeniden doğrulayın. Atlas adına ihale başvurusu yapılmaz."
        ),
        link="/ihaleler",
        label="İhale fırsatlarını incele",
    ),
    GuideRule(
        keywords=("firma doğrula", "firma dogrula", "firma kayd", "firma kayıt", "firma onay", "şirket doğrula", "şirket kayd", "şirket onay", "vergi levhas", "ticaret sicil", "imza sirküler", "doğrulanmış firma", "firma başvuru", "firma profil"),
        answer=(
            "Firma kaydı dört adımda ilerler: firma bilgileri (ticari ünvan, vergi no, şehir, iletişim), "
            "üretim kabiliyetleri, zorunlu belgeler ve başvuru özeti. Zorunlu belgeler vergi levhası, "
            "ticaret sicil gazetesi ve imza sirküleridir; dosyalar özel saklanır, yalnızca firma sahibi ve "
            "yetkili yönetici erişebilir. Başvuru inceleniyor durumuna geçer, yönetici belgeleri tek tek onaylar "
            "ve sonuç bildirim olarak gelir; reddedilirse eksik düzeltilip yeniden gönderilir. "
            "Doğrulama belge ve firma bilgisi kontrolüdür; kapasite, fiyat veya iş garantisi değildir."
        ),
        link="/firma-kayit",
        label="Firma kaydı ve doğrulama",
    ),
    GuideRule(
        keywords=("sistem nasıl", "nasıl kullanılır", "nereden başlay", "ilk kez geldim", "sistemi tanı", "ne işe yarıyor", "kullanım kılavuzu", "kullanım rehberi", "atlas nedir", "platform nasıl çalış"),
        answer=(
            "Atlas Endüstri Ağı işveren, üretici, yüklenici, tedarikçi, usta/ekip ve uluslararası iş ortaklarının "
            "proje ve tedarik süreçlerini tek çatı altında yürütmesine yardımcı olmak üzere kuruluyor. "
            "Sistem Nasıl Çalışır? rehberinde rolünüzü seçip dört adımlık yönlendirmeyi görebilir ve ilgili ekrana "
            "geçebilirsiniz. Firma kaydı, zorunlu belgeler ve yönetici doğrulaması da rehberde ayrı bölüm olarak anlatılır. "
            "Pilot özelliklerle gelecek hedefleri ayrı açıklanır."
        ),
        link="/nasil-calisir",
        label="Sistem nasıl çalışır?",
    ),
)

MATCHING_KEYWORDS: tuple[str, ...] = (
    "eşleştir", "eşleş", "benzer imalat", "aynı sektör", "aynı imalat", "partner firma", "üretim benzerliği"
)

SUPPORT_AND_AFTER_RULES: tuple[GuideRule, ...] = (
    GuideRule(
        keywords=("insanla görüş", "insan desteği", "yetkiliye ulaş", "telefonla görüş", "bizi ara", "geri aran", "geri arama", "destek talebi", "müşteri temsilc", "muhatap", "biriyle görüş", "iletişim kurmak", "yardım istiyorum"),
        answer=(
            "Atlas Endüstri Ağı pilotunda 7/24 çağrı merkezi bulunmuyor. Önce Atlas Asistan ve Sık Sorulan Sorular "
            "bölümünü kullanın. Çözülemeyen konular için Destek Merkezi üzerinden takip numaralı başvuru bırakabilirsiniz. "
            "Gerekli görülürse telefonla geri arama değerlendirilebilir; kesin süre taahhüdü yoktur."
        ),
        link="/destek",
        label="Destek talebi aç",
    ),
)

LIFECYCLE_KEYWORDS: tuple[str, ...] = (
    "proje fırsatı", "ihale araştır", "proje takip", "proje yaşam döngüsü", "proje yönetimi", "işin teslim", "belediye projesi", "devlet projesi"
)

TRAILING_RULES: tuple[GuideRule, ...] = (
    GuideRule(
        keywords=("proje aç", "yeni proje", "proje oluştur", "taahhüt", "iş paketi"),
        answer=(
            "Firma adına proje veya taahhüt iş paketi açmadan önce faaliyet kapsamı, teslim süresi, konum, "
            "teknik çizim, belge/İSG, tedarik ve ticari şartları belirleyin. Sistemdeki demo projeler gerçek ilan değildir. "
            "Giriş yaptıktan sonra Projeler bölümünden başlayabilirsiniz."
        ),
        link="/projeler",
        label="Projeler",
    ),
    GuideRule(
        keywords=("fiyat", "ücret", "ne kadar", "paket", "hizmet bedeli"),
        answer=(
            "Pilot Tedarikçi Ön Araştırma Raporu başlangıç fiyatı 2.900 TL olarak ilan edilmiştir: "
            "bir iş kalemi, bir bölge, en çok üç araştırma adayı ve 2–4 sayfalık rapor. "
            "Nihai fiyat, vergi ve teslim şartları ancak yazılı teklifle netleşir. Sitede çevrim içi ödeme alınmaz."
        ),
        link="/hizmetler#pilot-paket",
        label="Pilot hizmeti incele",
    ),
    GuideRule(
        keywords=("teklif", "satınalma", "satın alma", "tedarikçi bul", "fason araştır"),
        answer=(
            "Tedarik ve alt yüklenici araştırmalarında önce teknik ihtiyaç formu alınır, ardından aday firmaların "
            "faaliyet alanları ve belgeleri değerlendirilir, sonra yazılı fiyat/kapsam teklifi hazırlanır. "
            "Firmalar doğrudan hizmet talebi gönderebilir."
        ),
        link="/hizmetler#teklif",
        label="Teklif iste",
    ),
    GuideRule(
        keywords=("belge", "sertifika", "myk", "isg", "iş güvenli", "yetkilendir", "onay"),
        answer=(
            "Belge ve İSG bölümünde mesleki yeterlilik ve geçerlilik tarihleri izlenir. "
            "Belge yüklenmesi kurum doğrulaması anlamına gelmez. Sağlık ve kimlik bilgilerini pilot sistemde paylaşmayın; "
            "gerçek belge erişimi yetki ve KVKK testleri tamamlandıktan sonra kullanılmalıdır."
        ),
        link="/belgeler",
        label="Belge ekranı",
    ),
    GuideRule(
        keywords=("yurt dış", "uluslararas", "ihracat", "ithalat", "avrupa", "global"),
        answer=(
            "Yurt dışı işbirliği hizmetimiz henüz ön araştırma aşamasındadır. Hedef pazar, ürün/imalat kabiliyeti, "
            "uygunluk belgeleri, gümrük/teslim koşulları ve ticari muhatap doğrulaması bir arada ele alınır. "
            "Garanti edilmiş uluslararası ortaklık veya iş sözü verilmez."
        ),
        link="/hizmetler#teklif",
        label="Uluslararası talep",
    ),
    GuideRule(
        keywords=("usta", "ekip", "kaynakçı", "personel", "çalışan"),
        answer=(
            "Usta ve ekip havuzu, mesleki yetkinlikleri ve proje ihtiyaçlarını değerlendirme amacıyla geliştirilmiştir. "
            "Personel istihdam aracılığı, işçi temini ve SGK/İŞKUR yükümlülükleri ayrıca hukuken değerlendirilmelidir. "
            "Pilot aşamada demo kişileri gerçek çalışan sanmayın."
        ),
        link="/ekip-havuzu",
        label="Ekip havuzu",
    ),
    GuideRule(
        keywords=("eğitim", "akademi", "mesleki gelişim", "kurs"),
        answer=(
            "Atlas Akademi, eğitim kurumu ve belgelendirme partnerleriyle geliştirilecek gelecek modüldür. "
            "Henüz kurs veya resmi sertifika vermiyoruz. Talebinizi B2B hizmet formunda ileterek ihtiyaç türünü paylaşabilirsiniz."
        ),
        link="/hizmetler#teklif",
        label="Gelişim talebi",
    ),
    GuideRule(
        keywords=("gizlilik", "kişisel veri", "kvkk", "veri güvenliği"),
        answer=(
            "Kişisel veriler ve ticari gizlilik için veri bilgilendirme sayfasını inceleyin. "
            "Sağlık raporu, TC kimlik numarası veya banka verisi paylaşmayın. "
            "Verilerin kullanımı ve saklanması için yasal kontroller pilot açılış sürecindedir."
        ),
        link="/gizlilik",
        label="Gizlilik bilgisi",
    ),
)


def tr_lower(value: str) -> str:
    """Lowercase Turkish strings accurately so İ -> i and I -> ı."""
    return str(value or "").replace("İ", "i").replace("I", "ı").lower()


def clean_message(value: str) -> str:
    """Strip control chars and limit length to MAX_MESSAGE_LENGTH."""
    cleaned = _CONTROL_CHARS.sub("", str(value or "")).strip()
    return cleaned[:MAX_MESSAGE_LENGTH]


def _reply(answer: str, link: str = "", label: str = "", mode: str = "workflow") -> dict:
    return {"ok": True, "answer": answer, "link": link, "label": label, "mode": mode}


def route_industry_question(message: str, is_authenticated: bool = False) -> dict:
    """Return a deterministic Turkish guidance response for an Atlas process query."""
    normalized = tr_lower(clean_message(message))

    for rule in RULES:
        if any(kw in normalized for kw in rule.keywords):
            return _reply(rule.answer, rule.link, rule.label, rule.mode)

    if any(kw in normalized for kw in MATCHING_KEYWORDS):
        if is_authenticated:
            return _reply(
                "Onaylı firmalar arasında benzer üretim süreçlerini karşılaştırabilirsiniz. "
                "Şirketin doğrulanmış ve işbirliği paylaşımına izin vermiş olması gerekir.",
                "/dogrulanmis-ag",
                "Doğrulanmış firma ağı",
            )
        return _reply(
            "Benzer imalat yapan firmalarla ticari eşleştirmeyi hedefliyoruz. "
            "Gerçek ortaklık kurulmadan önce üretim yeteneği, kalite belgeleri, teslim kapasitesi ve "
            "ilgili firmanın işbirliği isteği doğrulanmalıdır. İhtiyacınızı kurumsal talep formundan iletebilirsiniz.",
            "/hizmetler#teklif",
            "İşbirliği talebi bırak",
        )

    for rule in SUPPORT_AND_AFTER_RULES:
        if any(kw in normalized for kw in rule.keywords):
            return _reply(rule.answer, rule.link, rule.label, rule.mode)

    if any(kw in normalized for kw in LIFECYCLE_KEYWORDS):
        return _reply(
            "Atlas Endüstri Ağı proje keşfinden teslim/kabule kadar çoklu çözüm yaklaşımı geliştiriyor. "
            "Pilot dönemde ihtiyaç analizi, araştırma ve ticari proje koordinasyonu ile başlıyoruz; "
            "doğrudan taahhüt ve işçi temini gerekli yetkilerden sonra mümkün olabilir.",
            "/cozumler",
            "Projeden teslime çözümler",
        )

    for rule in TRAILING_RULES:
        if any(kw in normalized for kw in rule.keywords):
            return _reply(rule.answer, rule.link, rule.label, rule.mode)

    return _reply(
        "Size proje, tedarik, alt yüklenici, üretim benzerliği, belge, teklif ve uluslararası işbirliği "
        "süreçlerinde yardımcı olabilirim. Sorunuzu bu başlıklardan biriyle ayrıntılandırın veya hizmet talebi bırakın.",
        "/hizmetler#teklif",
        "Teklif formu",
        mode="fallback",
    )

// Route availability is not functional parity. Keep this explicit list in sync with App.jsx.
export const routeInventory = {
  "public": [
    "/hizmetler",
    "/ilk-hizmet",
    "/gizlilik",
    "/cozumler",
    "/destek",
    "/nasil-calisir",
    "/ihaleler",
    "/calisan-haklari",
    "/esnek-kazanc"
  ],
  "auth": [
    "/login",
    "/register",
    "/forgot-password",
    "/reset-password"
  ],
  "private": [
    "/",
    "/projeler",
    "/guvenli-talep",
    "/guvenlik-merkezi",
    "/projeler/:id",
    "/is-talepleri",
    "/teklifler",
    "/ekip-havuzu",
    "/belgeler",
    "/firmalar",
    "/firma-kayit",
    "/firma-dogrulama",
    "/eslestirme",
    "/dogrulanmis-ag",
    "/ticari-talepler",
    "/verimlilik-pilotu",
    "/esnek-gorev-pilotu",
    "/proje-merkezi",
    "/destek-merkezi",
    "/lansman-hazirlik",
    "/ihale-yayinlari",
    "/ihale-analizi",
    "/ihale-bildirimleri",
    "/calisan-koruma",
    "/whatsapp-kurulum",
    "/raporlar",
    "/bildirimler",
    "/yonetim"
  ],
  "disabled": [
    "Mfa",
    "OAuthConsent"
  ],
  "admin": [
    "/yonetim",
    "/firma-dogrulama",
    "/destek-merkezi",
    "/lansman-hazirlik",
    "/ticari-talepler",
    "/ihale-yayinlari",
    "/ihale-analizi",
    "/verimlilik-pilotu",
    "/esnek-gorev-pilotu",
    "/calisan-koruma",
    "/whatsapp-kurulum",
    "/proje-merkezi",
    "/eslestirme",
    "/raporlar",
    "/guvenlik-merkezi"
  ]
};

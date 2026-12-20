export function scanLabel(value) {
  switch (value) {
    case 'clear': return 'Tarama uyarı vermedi. Belge onayı bekleniyor.';
    case 'blocked': return 'Tarama uyarısı nedeniyle dosya engellendi.';
    case 'error': return 'Tarama tamamlanamadı. Dosya karantinada kaldı.';
    case 'pending': return 'Tarama bekleniyor.';
    default: return 'Tarama sonucu alınamadı.';
  }
}

import { ClipboardList } from 'lucide-react';

export default function SecurityAuditPanel() {
  return (
    <section className="rounded-xl border border-border bg-card p-5">
      <h2 className="flex items-center gap-2 text-base font-extrabold">
        <ClipboardList size={18} /> Kritik işlem kayıtları
      </h2>
      <p className="mt-2 text-xs leading-5 text-muted-foreground">
        Bağımsız yönetici denetim kaydı kaynağı bu ekrana henüz bağlı değil.
      </p>
    </section>
  );
}

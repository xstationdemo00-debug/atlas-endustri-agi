import { NavLink } from 'react-router-dom';

const links = [
  ['/hizmetler', 'Sanayi hizmetleri'],
  ['/ilk-hizmet', 'Hizmet talebi'],
  ['/cozumler', 'Proje çözümleri'],
  ['/ihaleler', 'İhale fırsatları'],
  ['/nasil-calisir', 'Nasıl çalışır?'],
  ['/esnek-kazanc', 'Esnek kazanç'],
  ['/calisan-haklari', 'Çalışan hakları'],
  ['/destek', 'Destek'],
  ['/gizlilik', 'Gizlilik'],
];

export default function PublicAtlasNav() {
  return (
    <nav aria-label="Atlas açık sayfaları" className="border-b border-slate-200 bg-white text-slate-900">
      <div className="mx-auto flex max-w-6xl flex-wrap gap-x-3 gap-y-1 px-4 py-2 text-xs font-semibold">
        {links.map(([path, label]) => (
          <NavLink key={path} to={path} className="rounded px-2 py-2 hover:bg-slate-100 aria-[current=page]:bg-amber-100">
            {label}
          </NavLink>
        ))}
      </div>
    </nav>
  );
}

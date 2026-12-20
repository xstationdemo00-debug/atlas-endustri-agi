import { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { neonAuth } from '@/lib/neonAuthClient';
import { readPasswordResetCallback } from '@/lib/passwordRecovery';

export default function ResetPassword() {
  const navigate = useNavigate();
  const [{ token, cleanUrl }] = useState(() => readPasswordResetCallback(window.location.href));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [invalid, setInvalid] = useState(!token);

  useEffect(() => {
    if (window.location.href !== cleanUrl) {
      window.history.replaceState(window.history.state, '', cleanUrl);
    }
  }, [cleanUrl]);

  async function onSubmit(event) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const newPassword = data.get('password');
    if (newPassword !== data.get('confirmation')) {
      setError('Parolalar eşleşmiyor.');
      return;
    }
    setError('');
    setBusy(true);
    try {
      const result = await neonAuth.resetPassword({ token, newPassword });
      if (result.error) throw result.error;
      navigate('/login', { replace: true, state: { passwordReset: true } });
    } catch (failure) {
      if (failure?.code === 'bad_jwt') setInvalid(true);
      else setError('Parola sıfırlanamadı. Daha sonra tekrar deneyin.');
    } finally {
      setBusy(false);
    }
  }

  return <main className="max-w-md mx-auto mt-12 rounded-xl bg-white border shadow-lg p-7 text-slate-900">
    <h1 className="text-2xl font-extrabold">Yeni parola belirle</h1>
    <p className="mt-1 mb-5 text-sm text-slate-600">En az 12 karakterli bir parola girin.</p>
    {invalid ? <p role="alert" className="text-sm text-red-800">Bağlantı geçersiz veya süresi dolmuş. <Link className="underline font-semibold" to="/forgot-password">Yeni bağlantı isteyin.</Link></p>
      : !neonAuth ? <p role="alert" className="text-sm text-red-800">Parola sıfırlama servisi yapılandırılmamış.</p>
      : <form onSubmit={onSubmit} className="space-y-4">
        <label className="block text-sm font-semibold">Yeni parola
          <input name="password" required type="password" autoComplete="new-password" minLength={12} className="block mt-1 w-full rounded-md border border-slate-300 p-3" />
        </label>
        <label className="block text-sm font-semibold">Yeni parola tekrar
          <input name="confirmation" required type="password" autoComplete="new-password" minLength={12} className="block mt-1 w-full rounded-md border border-slate-300 p-3" />
        </label>
        {error && <p role="alert" className="rounded bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        <button disabled={busy} className="w-full rounded-md bg-slate-900 px-4 py-3 text-white font-semibold disabled:opacity-60">
          {busy ? 'Parola sıfırlanıyor…' : 'Parolayı sıfırla'}
        </button>
      </form>}
    <p className="mt-4 text-sm"><Link className="underline font-semibold" to="/login">Girişe dön</Link></p>
  </main>;
}

import { useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { neonAuth } from '@/lib/neonAuthClient';
import { authPagePath, safeReturnTo } from '@/lib/authReturnTo';
import { passwordResetRedirect } from '@/lib/passwordRecovery';

export default function ForgotPassword() {
  const { search } = useLocation();
  const loginPath = authPagePath('/login', safeReturnTo(search));
  const [busy, setBusy] = useState(false);
  const [sent, setSent] = useState(false);
  const [error, setError] = useState('');

  async function onSubmit(event) {
    event.preventDefault();
    const email = new FormData(event.currentTarget).get('email').trim();
    setError('');
    setBusy(true);
    try {
      const result = await neonAuth.requestPasswordReset({
        email, redirectTo: passwordResetRedirect(window.location),
      });
      if (result.error) throw result.error;
      setSent(true);
    } catch {
      setError('Parola sıfırlama isteği gönderilemedi. Daha sonra tekrar deneyin.');
    } finally {
      setBusy(false);
    }
  }

  return <main className="max-w-md mx-auto mt-12 rounded-xl bg-white border shadow-lg p-7 text-slate-900">
    <h1 className="text-2xl font-extrabold">Parolamı unuttum</h1>
    <p className="mt-1 mb-5 text-sm text-slate-600">Parola sıfırlama bağlantısı isteyin.</p>
    {!neonAuth ? <p role="alert" className="text-sm text-red-800">Parola sıfırlama servisi yapılandırılmamış.</p>
      : sent ? <p role="status" className="text-sm text-green-800">Bu e-posta adresi kayıtlıysa bir parola sıfırlama bağlantısı gönderilir.</p>
      : <form onSubmit={onSubmit} className="space-y-4">
        <label className="block text-sm font-semibold">E-posta
          <input name="email" required type="email" autoComplete="email" maxLength={254} className="block mt-1 w-full rounded-md border border-slate-300 p-3" />
        </label>
        {error && <p role="alert" className="rounded bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        <button disabled={busy} className="w-full rounded-md bg-slate-900 px-4 py-3 text-white font-semibold disabled:opacity-60">
          {busy ? 'İstek gönderiliyor…' : 'Sıfırlama bağlantısı gönder'}
        </button>
      </form>}
    <p className="mt-4 text-sm"><Link className="underline font-semibold" to={loginPath}>Girişe dön</Link></p>
  </main>;
}

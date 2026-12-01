import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const origin = 'http://127.0.0.1:4175';
const token = 'synthetic-reset-token';
const password = 'synthetic-new-password';
const browser = await chromium.launch({
  executablePath: process.env.ATLAS_CHROMIUM_PATH || undefined,
});

try {
  const page = await browser.newPage({
    viewport: { width: 390, height: 844 },
    isMobile: true,
  });
  const requests = [];
  await page.route('**/*', async (route) => {
    const request = route.request();
    const url = new URL(request.url());
    if (url.origin !== origin) return route.abort();
    if (!url.pathname.startsWith('/test-auth/')) return route.continue();

    if (url.pathname === '/test-auth/get-session') {
      return route.fulfill({ json: null });
    }
    if (request.method() !== 'POST') return route.abort();

    const body = request.postDataJSON();
    requests.push({ path: url.pathname, body });
    if (url.pathname === '/test-auth/request-password-reset') {
      return route.fulfill({ json: { status: true } });
    }
    if (url.pathname === '/test-auth/reset-password') {
      return body.token === token
        ? route.fulfill({ json: { status: true } })
        : route.fulfill({ status: 400, json: { code: 'INVALID_TOKEN', message: 'Invalid token' } });
    }
    return route.abort();
  });

  await page.goto(origin + '/#/forgot-password');
  await page.getByLabel('E-posta').fill('test@example.invalid');
  await page.getByRole('button', { name: 'Sıfırlama bağlantısı gönder' }).click();
  await page.getByRole('status').filter({ hasText: 'Bu e-posta adresi kayıtlıysa' }).waitFor();
  assert.deepEqual(requests[0], {
    path: '/test-auth/request-password-reset',
    body: { email: 'test@example.invalid', redirectTo: origin + '/#/reset-password' },
  });

  await page.goto(origin + '/?token=' + token + '#/reset-password');
  await page.waitForURL(origin + '/#/reset-password');
  await page.getByLabel('Yeni parola', { exact: true }).fill(password);
  await page.getByLabel('Yeni parola tekrar').fill('different-test-password');
  await page.getByRole('button', { name: 'Parolayı sıfırla' }).click();
  await page.getByRole('alert').filter({ hasText: 'Parolalar eşleşmiyor' }).waitFor();
  assert.equal(requests.length, 1);

  await page.getByLabel('Yeni parola tekrar').fill(password);
  await page.getByRole('button', { name: 'Parolayı sıfırla' }).click();
  await page.waitForURL(origin + '/#/login');
  await page.getByRole('status').filter({ hasText: 'Parolanız sıfırlandı' }).waitFor();
  assert.deepEqual(requests[1], {
    path: '/test-auth/reset-password',
    body: { token, newPassword: password },
  });

  await page.goto(origin + '/?token=expired-test-token#/reset-password');
  await page.waitForURL(origin + '/#/reset-password');
  await page.getByLabel('Yeni parola', { exact: true }).fill(password);
  await page.getByLabel('Yeni parola tekrar').fill(password);
  await page.getByRole('button', { name: 'Parolayı sıfırla' }).click();
  await page.getByRole('link', { name: 'Yeni bağlantı isteyin.' }).click();
  await page.waitForURL(origin + '/#/forgot-password');
  assert.equal(requests.length, 3);
  console.log('Password recovery browser checks passed with a simulated auth service.');
} finally {
  await browser.close();
}

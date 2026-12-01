import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const origin = 'http://127.0.0.1:4175';
const browser = await chromium.launch({
  executablePath: process.env.ATLAS_CHROMIUM_PATH || undefined,
});

try {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, isMobile: true });
  await page.route('**/*', (route) => new URL(route.request().url()).origin === origin
    ? route.continue() : route.abort());

  let submissions = 0;
  page.on('request', (request) => {
    if (request.url() === origin + '/api/inquiries' && request.method() === 'POST') submissions++;
  });

  await page.goto(origin + '/#/ilk-hizmet');
  const navigation = page.getByRole('navigation', { name: 'Atlas açık sayfaları' });
  const publicLinks = await navigation.getByRole('link').evaluateAll((links) =>
    links.map((link) => ({ label: link.textContent.trim(), href: link.getAttribute('href') })));
  assert.equal(publicLinks.length, 9);
  for (const { label, href } of publicLinks) {
    const link = navigation.getByRole('link', { name: label, exact: true });
    await link.click();
    await page.waitForURL(new URL(href, origin).href);
    await link.and(navigation.locator('[aria-current="page"]')).waitFor();
  }

  const privateRoute = '/projeler/sample?tab=overview';
  await page.goto(origin + '/#' + privateRoute);
  await page.waitForURL((url) => url.hash.startsWith('#/login?'));
  assert.equal(new URLSearchParams(new URL(page.url()).hash.split('?')[1]).get('returnTo'), privateRoute);

  await page.goto(origin + '/#/hizmetler');
  await page.getByRole('button', { name: 'Hizmet için teklif iste' }).click();
  const form = page.locator('#teklif form');
  await form.getByLabel('Firma / işletme adı').fill('Atlas Örnek İmalat');
  await form.getByLabel('İlgili kişi').fill('Örnek Kullanıcı');
  await form.getByLabel('İş e-postası').fill('atlas-smoke@example.invalid');
  await form.getByLabel('Proje / tedarik ihtiyacı').fill('Örnek üretim işi için teknik değerlendirme talebi.');

  const consent = form.getByRole('checkbox');
  const submit = form.getByRole('button', { name: 'Teklif talebini gönder' });
  await submit.click();
  assert.equal(await consent.evaluate((field) => field.validity.valueMissing), true);
  assert.equal(submissions, 0);

  await consent.check();
  const [response] = await Promise.all([
    page.waitForResponse((item) => item.url() === origin + '/api/inquiries'),
    submit.click(),
  ]);
  assert.equal(response.status(), 201);
  const { reference } = await response.json();
  assert.ok(reference);
  const status = form.getByRole('status').filter({ hasText: 'Takip numarası: ' + reference });
  await status.waitFor();
  assert.equal(submissions, 1);
  process.stdout.write(reference + '\n');
} finally {
  await browser.close();
}

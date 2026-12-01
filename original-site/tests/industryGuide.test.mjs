import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {
  ATLAS_INDUSTRY_GUIDE_URL,
  askIndustryGuide,
  sanitizeGuideLink,
} from '../src/lib/industryGuide.js';

const read = (path) => fs.readFileSync(new URL(path, import.meta.url), 'utf8');

test('IndustryAssistant uses independent industryGuide API without Base44 runtime', () => {
  const component = read('../src/components/IndustryAssistant.jsx');
  assert.ok(component.includes('askIndustryGuide'));
  assert.ok(!component.includes('/functions/industryGuide'));
  assert.ok(!/base44/i.test(component));
});

test('sanitizeGuideLink rejects external or protocol-relative links', () => {
  assert.equal(sanitizeGuideLink('/ihaleler'), '/ihaleler');
  assert.equal(sanitizeGuideLink('/hizmetler#teklif'), '/hizmetler#teklif');
  assert.equal(sanitizeGuideLink('https://evil.invalid'), '');
  assert.equal(sanitizeGuideLink('//evil.invalid'), '');
  assert.equal(sanitizeGuideLink('javascript:alert(1)'), '');
});

test('askIndustryGuide validates message length before network calls', async () => {
  let called = false;
  await assert.rejects(
    askIndustryGuide({ message: 'a' }, { fetchImpl: async () => { called = true; } }),
    /Lütfen sorunuzu yazın/
  );
  assert.equal(called, false);
});

test('askIndustryGuide posts once and returns sanitized independent guidance', async () => {
  const calls = [];
  const fetchImpl = async (url, options = {}) => {
    calls.push({ url, options });
    return {
      ok: true,
      status: 200,
      json: async () => ({
        ok: true,
        answer: 'Pilot paket 2.900 TL başlangıç fiyatıdır.',
        link: '/hizmetler#pilot-paket',
        label: 'Pilot hizmeti incele',
        mode: 'workflow',
      }),
    };
  };

  const result = await askIndustryGuide(
    { message: 'Fiyat nedir?', isAuthenticated: true },
    { fetchImpl }
  );

  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, ATLAS_INDUSTRY_GUIDE_URL);
  assert.equal(calls[0].options.method, 'POST');
  assert.deepEqual(JSON.parse(calls[0].options.body), {
    message: 'Fiyat nedir?',
    authenticated: true,
  });
  assert.equal(result.ok, true);
  assert.equal(result.link, '/hizmetler#pilot-paket');
  assert.equal(result.label, 'Pilot hizmeti incele');
});

test('askIndustryGuide maps rate-limit and malformed responses to safe errors', async () => {
  await assert.rejects(
    askIndustryGuide(
      { message: 'fiyat nedir' },
      { fetchImpl: async () => ({ ok: false, status: 429, json: async () => ({}) }) }
    ),
    /Çok sık asistan isteği/
  );

  await assert.rejects(
    askIndustryGuide(
      { message: 'fiyat nedir' },
      { fetchImpl: async () => ({ ok: true, status: 200, json: async () => ({ ok: false }) }) }
    ),
    /Asistan yanıtı alınamadı/
  );
});

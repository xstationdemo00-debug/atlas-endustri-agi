import test from 'node:test';
import assert from 'node:assert/strict';
import { getCaptchaConfig } from '../src/lib/captchaConfig.js';

test('independent CAPTCHA config uses public GET and preserves disabled state', async () => {
  const disabled = { enabled: false, site_key: null, protection: 'verified_neon_auth_with_daily_rate_limit' };
  const config = await getCaptchaConfig(async (url, options) => {
    assert.equal(url, 'https://atlas-endustri-agi-independent.onrender.com/api/captcha-config');
    assert.deepEqual(options, { method: 'GET', cache: 'no-store', credentials: 'omit' });
    return Response.json(disabled);
  });
  assert.deepEqual(config, disabled);
});

test('network and malformed responses are distinct from a disabled configuration', async () => {
  await assert.rejects(getCaptchaConfig(async () => new Response(null, { status: 503 })), /alınamadı/);
  await assert.rejects(getCaptchaConfig(async () => Response.json({})), /geçersiz/);
  await assert.rejects(getCaptchaConfig(async () => Response.json({ enabled: true, site_key: null })), /geçersiz/);
});

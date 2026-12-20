import { ATLAS_API_BASE } from './atlasApi.js';

const CAPTCHA_CONFIG_URL = ATLAS_API_BASE + '/api/captcha-config';

export async function getCaptchaConfig(fetchConfig = fetch) {
  const response = await fetchConfig(CAPTCHA_CONFIG_URL, {
    method: 'GET', cache: 'no-store', credentials: 'omit',
  });
  if (!response.ok) throw new Error('CAPTCHA durumu alınamadı.');
  const config = await response.json();
  if (typeof config?.enabled !== 'boolean' ||
      (config.enabled && (typeof config.site_key !== 'string' || !config.site_key.trim()))) {
    throw new Error('CAPTCHA yanıtı geçersiz.');
  }
  return config;
}

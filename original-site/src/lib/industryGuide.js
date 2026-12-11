import { ATLAS_API_BASE } from './atlasApi.js';
import { cleanText } from './publicInquiry.js';

export const ATLAS_INDUSTRY_GUIDE_URL = ATLAS_API_BASE + '/api/industry-guide';

export function sanitizeGuideLink(link) {
  if (typeof link !== 'string') return '';
  if (!link.startsWith('/') || link.startsWith('//')) return '';
  return link;
}

/**
 * Call the independent FastAPI industry-guide endpoint without Base44.
 *
 * POST requests are never retried automatically. Never forwards client-side
 * admin roles; authentication state only affects member-safe route hints.
 */
export async function askIndustryGuide(input = {}, options = {}) {
  const fetchImpl = options.fetchImpl ?? fetch;
  const message = cleanText(input.message, 650);
  if (message.length < 2) {
    throw new Error('Lütfen sorunuzu yazın.');
  }

  let response;
  try {
    response = await fetchImpl(ATLAS_INDUSTRY_GUIDE_URL, {
      method: 'POST',
      credentials: 'omit',
      cache: 'no-store',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({
        message,
        authenticated: Boolean(input.isAuthenticated),
      }),
    });
  } catch {
    throw new Error('Atlas asistan sunucusuna ulaşılamadı.');
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok || data?.ok !== true || typeof data?.answer !== 'string' || !data.answer.trim()) {
    if (response.status === 429) {
      throw new Error('Çok sık asistan isteği gönderildi, kısa bir süre sonra tekrar deneyin.');
    }
    const detail = typeof data?.detail === 'string'
      ? data.detail
      : typeof data?.error === 'string'
        ? data.error
        : '';
    throw new Error(detail || 'Asistan yanıtı alınamadı.');
  }

  return {
    ok: true,
    answer: data.answer.slice(0, 2000),
    link: sanitizeGuideLink(data.link),
    label: typeof data.label === 'string' ? data.label.slice(0, 70) : '',
    mode: typeof data.mode === 'string' ? data.mode : 'workflow',
  };
}

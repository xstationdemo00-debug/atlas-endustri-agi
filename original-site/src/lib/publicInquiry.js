import { fetchJsonWithWarmup } from './fetchWithWarmup.js';

/**
 * Shared client for the independent Atlas intake API.
 *
 * The recovered Base44 page used the unsupported `/functions/submitServiceInquiry`
 * endpoint. This module is the Base44-free replacement: it validates the public
 * form, wakes the free Render instance with a safe GET, and only reports success
 * when the API returns a persisted reference.
 */
export const ATLAS_API_BASE = 'https://atlas-endustri-agi-independent.onrender.com';
export const ATLAS_INTAKE = ATLAS_API_BASE + '/api/inquiries';
export const ATLAS_HEALTH = ATLAS_API_BASE + '/api/health';
export const PUBLIC_RECIPIENT = 'xstationdemo00@gmail.com';

// The independent intake table currently accepts three audited service types.
// Original Atlas service ids are mapped to those types; the original id and label
// are also written into the description so operators do not lose the selection.
export const SERVICE_TYPE_MAP = Object.freeze({
  supplier_research: 'supplier_research',
  subcontractor_research: 'subcontractor_research',
  procurement_scope: 'technical_review',
  turkey_partnership: 'supplier_research',
  crossborder_partnership: 'supplier_research',
  project_lifecycle: 'technical_review',
  team_need_analysis: 'technical_review',
});

const API_SERVICE_TYPES = new Set(['supplier_research', 'subcontractor_research', 'technical_review']);
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export function cleanText(value, maxLength = 450) {
  return String(value ?? '').trim().slice(0, maxLength);
}

export function toApiServiceType(serviceId) {
  const id = cleanText(serviceId, 64);
  const mapped = SERVICE_TYPE_MAP[id] || (API_SERVICE_TYPES.has(id) ? id : '');
  if (!mapped) throw new Error('Geçersiz hizmet türü.');
  return mapped;
}

export function buildInquiryPayload(input = {}) {
  const service = cleanText(input.service, 64);
  const serviceName = cleanText(input.serviceName, 140);
  const phone = cleanText(input.phone, 40);
  const rawDescription = cleanText(input.description, 3000);

  const details = [];
  if (serviceName) details.push('Hizmet: ' + serviceName + (service ? ' [' + service + ']' : ''));
  // The independent table has no phone column. Keep the optional phone with the
  // private inquiry note instead of silently dropping information the user shared.
  if (phone) details.push('Telefon: ' + phone);

  const prefix = details.length ? details.join('\n') + '\n\n' : '';
  const available = Math.max(0, 3000 - prefix.length);

  return {
    company_name: cleanText(input.company, 180),
    contact_name: cleanText(input.contact, 140),
    contact_email: cleanText(input.email, 254).toLowerCase(),
    city: cleanText(input.city, 120),
    service_type: toApiServiceType(service),
    description: (prefix + rawDescription.slice(0, available)).slice(0, 3000),
    consent: input.consent === true,
    website: cleanText(input.website, 150),
  };
}

export function validateInquiryPayload(payload) {
  if (payload.company_name.length < 2) throw new Error('Firma adı en az 2 karakter olmalı.');
  if (payload.contact_name.length < 2) throw new Error('İlgili kişi en az 2 karakter olmalı.');
  if (!EMAIL_RE.test(payload.contact_email)) throw new Error('Geçerli bir e-posta adresi girin.');
  if (payload.description.length < 20) throw new Error('İş kapsamı en az 20 karakter olmalı.');
  if (payload.consent !== true) throw new Error('Kişisel veri bilgilendirmesini onaylamanız gerekiyor.');
  if (payload.website) throw new Error('Talep doğrulanamadı. Bilgileri kontrol edip tekrar deneyin.');
  return payload;
}

/**
 * Submit a public inquiry to the independent API.
 *
 * POST requests are never retried automatically. Only the idempotent health GET
 * is retried, which is safe and lets the free Render instance wake up first.
 */
export async function submitPublicInquiry(input = {}, options = {}) {
  const fetchImpl = options.fetchImpl ?? fetch;
  const onStatus = options.onStatus;
  const payload = validateInquiryPayload(buildInquiryPayload(input));

  onStatus?.('checking');
  const health = await fetchJsonWithWarmup(
    ATLAS_HEALTH,
    {
      method: 'GET',
      credentials: 'omit',
      cache: 'no-store',
      headers: { Accept: 'application/json' },
    },
    {
      fetchImpl,
      onRetry: () => onStatus?.('waking'),
    }
  );

  if (health?.database !== 'ready') {
    throw new Error('Veritabanı şu anda hazır değil. Talebi e-postayla gönderebilirsiniz.');
  }

  onStatus?.('saving');
  let response;
  try {
    response = await fetchImpl(ATLAS_INTAKE, {
      method: 'POST',
      credentials: 'omit',
      cache: 'no-store',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(payload),
    });
  } catch {
    throw new Error('Atlas veri sunucusuna ulaşılamadı. Talebi e-postayla gönderebilirsiniz.');
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok || data.received !== true || !data.reference) {
    if (response.status === 429) {
      throw new Error('Çok sık deneme yapıldı, daha sonra deneyin.');
    }
    const detail = typeof data?.detail === 'string' ? data.detail : '';
    throw new Error(detail || 'Talep Atlas sistemine kaydedilemedi. E-posta yöntemini kullanabilirsiniz.');
  }

  return data;
}

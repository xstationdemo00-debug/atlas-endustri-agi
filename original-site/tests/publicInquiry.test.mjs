import test from 'node:test';
import assert from 'node:assert/strict';
import {
  ATLAS_HEALTH,
  ATLAS_INTAKE,
  buildInquiryPayload,
  submitPublicInquiry,
  toApiServiceType,
} from '../src/lib/publicInquiry.js';

const validInput = (overrides = {}) => ({
  company: 'Atlas test firması',
  contact: 'Atlas test kişisi',
  email: 'test@example.com',
  phone: '',
  city: 'Ankara',
  service: 'project_lifecycle',
  serviceName: 'Proje süreci ve çoklu çözüm analizi',
  description: 'Paslanmaz çelik tedarikçi araştırması için destek istiyoruz.',
  consent: true,
  website: '',
  ...overrides,
});

test('maps every recovered Atlas service id to a supported intake type', () => {
  assert.equal(toApiServiceType('supplier_research'), 'supplier_research');
  assert.equal(toApiServiceType('subcontractor_research'), 'subcontractor_research');
  assert.equal(toApiServiceType('procurement_scope'), 'technical_review');
  assert.equal(toApiServiceType('turkey_partnership'), 'supplier_research');
  assert.equal(toApiServiceType('crossborder_partnership'), 'supplier_research');
  assert.equal(toApiServiceType('project_lifecycle'), 'technical_review');
  assert.equal(toApiServiceType('team_need_analysis'), 'technical_review');
  assert.throws(() => toApiServiceType('paid_worker_matching'), /Geçersiz hizmet türü/);
});

test('builds a private payload with the original service detail and optional phone', () => {
  const payload = buildInquiryPayload({
    company: '  Atlas Test  ',
    contact: ' Test Kişi ',
    email: ' TEST@EXAMPLE.COM ',
    phone: ' 555 111 22 33 ',
    city: ' Ankara ',
    service: 'turkey_partnership',
    serviceName: 'Türkiye iş ortaklığı araştırması',
    description: '  Paslanmaz çelik tedarikçi araştırması için destek istiyoruz.  ',
    consent: true,
    website: '',
  });
  assert.equal(payload.company_name, 'Atlas Test');
  assert.equal(payload.contact_name, 'Test Kişi');
  assert.equal(payload.contact_email, 'test@example.com');
  assert.equal(payload.city, 'Ankara');
  assert.equal(payload.service_type, 'supplier_research');
  assert.match(payload.description, /Hizmet: Türkiye iş ortaklığı araştırması \[turkey_partnership\]/);
  assert.match(payload.description, /Telefon: 555 111 22 33/);
  assert.equal(payload.consent, true);
  assert.equal(payload.website, '');
});

test('keeps the description within the backend limit', () => {
  const payload = buildInquiryPayload(validInput({ description: 'x'.repeat(5000) }));
  assert.ok(payload.description.length <= 3000);
});

test('rejects invalid input before any network call', async () => {
  let called = false;
  const fetchImpl = async () => {
    called = true;
    throw new Error('network should not be called');
  };
  await assert.rejects(
    submitPublicInquiry(validInput({ company: 'A' }), { fetchImpl }),
    /Firma adı en az 2 karakter/
  );
  await assert.rejects(
    submitPublicInquiry(validInput({ email: 'bad-address' }), { fetchImpl }),
    /Geçerli bir e-posta/
  );
  await assert.rejects(
    submitPublicInquiry(validInput({ consent: false }), { fetchImpl }),
    /onaylamanız gerekiyor/
  );
  assert.equal(called, false);
});

test('does not send honeypot submissions', async () => {
  let called = false;
  await assert.rejects(
    submitPublicInquiry(validInput({ website: 'bot' }), {
      fetchImpl: async () => {
        called = true;
      },
    }),
    /doğrulanamadı/
  );
  assert.equal(called, false);
});

test('preflights health with GET then posts once and returns the saved reference', async () => {
  const calls = [];
  const statuses = [];
  const fetchImpl = async (url, options = {}) => {
    calls.push({ url, options });
    if (url === ATLAS_HEALTH) {
      return { ok: true, status: 200, json: async () => ({ database: 'ready' }) };
    }
    return { ok: true, status: 201, json: async () => ({ received: true, reference: 'req-123' }) };
  };

  const data = await submitPublicInquiry(validInput(), {
    fetchImpl,
    onStatus: (status) => statuses.push(status),
  });

  assert.equal(data.reference, 'req-123');
  assert.equal(calls.length, 2);
  assert.equal(calls[0].url, ATLAS_HEALTH);
  assert.equal(calls[0].options.method, 'GET');
  assert.equal(calls[1].url, ATLAS_INTAKE);
  assert.equal(calls[1].options.method, 'POST');
  const body = JSON.parse(calls[1].options.body);
  assert.equal(body.service_type, 'technical_review');
  assert.equal(body.consent, true);
  assert.equal(body.website, '');
  assert.deepEqual(statuses, ['checking', 'saving']);
});

test('does not post when the database is not ready', async () => {
  const calls = [];
  const fetchImpl = async (url) => {
    calls.push(url);
    return { ok: true, status: 200, json: async () => ({ database: 'not_configured_or_unreachable' }) };
  };
  await assert.rejects(submitPublicInquiry(validInput(), { fetchImpl }), /Veritabanı şu anda hazır değil/);
  assert.deepEqual(calls, [ATLAS_HEALTH]);
});

test('never reports success without a persisted reference', async () => {
  const fetchImpl = async (url) => url === ATLAS_HEALTH
    ? { ok: true, status: 200, json: async () => ({ database: 'ready' }) }
    : { ok: true, status: 201, json: async () => ({ received: true, reference: '' }) };
  await assert.rejects(submitPublicInquiry(validInput(), { fetchImpl }), /kaydedilemedi/);
});

test('maps a rate-limit response to a clear error', async () => {
  const fetchImpl = async (url) => url === ATLAS_HEALTH
    ? { ok: true, status: 200, json: async () => ({ database: 'ready' }) }
    : { ok: false, status: 429, json: async () => ({ detail: 'rate limited' }) };
  await assert.rejects(submitPublicInquiry(validInput(), { fetchImpl }), /Çok sık deneme/);
});

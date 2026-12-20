import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const read=p=>fs.readFileSync(new URL(p,import.meta.url),'utf8');

test('Atlas recovered service page keeps its original sections and uses the independent intake',()=>{
  const page=read('../src/pages/CommercialServices.jsx');
  for (const text of [
    'Tedarikçi araştırması',
    'Türkiye iş ortaklığı araştırması',
    'Tedarikçi Ön Araştırma Raporu',
    '2.900 TL',
    'Çalışan emeğine güvence',
  ]) assert.ok(page.includes(text), 'Missing recovered content: '+text);
  assert.ok(page.includes('submitPublicInquiry'));
  assert.ok(!page.includes('/functions/submitServiceInquiry'));
  assert.ok(!/base44/i.test(page));
  assert.ok(!/href=["']#teklif/.test(page), 'HashRouter-safe offer navigation expected');
});

test('Public service page is not hidden and does not restore Base44 calls',()=>{
  const app=read('../src/App.jsx');
  assert.ok(!app.includes('#teklif form {display:none'));
  const page=read('../src/pages/CommercialServices.jsx');
  assert.ok(!page.includes('/functions/'));
});

test('Atlas service intake sends to independent DB only with consent and confirms saved record',()=>{
  const component=read('../src/components/commercial/PublicEmailInquiry.jsx');
  assert.ok(component.includes('submitPublicInquiry'));
  assert.ok(component.includes('consent:true'));
  assert.ok(component.includes('data.reference'));
  assert.ok(component.includes('setError('));
  assert.ok(component.includes('onClick={submit}'));
  assert.ok(component.includes('disabled={!ready||!consent||busy}'));

  const helper=read('../src/lib/publicInquiry.js');
  assert.ok(helper.includes('ATLAS_INTAKE'));
  assert.ok(helper.includes('ATLAS_HEALTH'));
  assert.ok(helper.includes('data.received !== true'));
  assert.ok(helper.includes('!data.reference'));
  assert.ok(helper.includes('response.ok'));
  assert.ok(helper.includes("method: 'POST'"));
});

import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeOwnerQuarantine, loadOwnerQuarantine, withdrawOwnerQuarantine } from '../src/lib/ownerQuarantine.js';
const company='74000000-0000-4000-8000-000000000001',upload='74100000-0000-4000-8000-000000000001';
const fixture=()=>({ok:true,company_id:company,items:[{upload_id:upload,type:'vergi_levhasi',format:'pdf',size_bytes:5,uploaded_at:'2026-12-04T01:00:00Z',state:'quarantined',content:'private-fixture'}]});
test('owner metadata only; empty list is explicit',()=>{
 assert.equal(JSON.stringify(normalizeOwnerQuarantine(fixture(),company)).includes('private-fixture'),false);
 assert.deepEqual(normalizeOwnerQuarantine({ok:true,company_id:company,items:[]},company),[]);
});
test('wrong company, duplicate type, ready state and malformed data fail closed',()=>{
 const wrong=fixture();wrong.company_id=upload;assert.throws(()=>normalizeOwnerQuarantine(wrong,company));
 for(const patch of [{state:'ready'},{size_bytes:0},{format:'html'},{upload_id:'bad'},{uploaded_at:'bad'}]){
  const d=fixture();Object.assign(d.items[0],patch);assert.throws(()=>normalizeOwnerQuarantine(d,company));
 }
 const d=fixture();d.items.push({...d.items[0],upload_id:company});assert.throws(()=>normalizeOwnerQuarantine(d,company));
});
test('only owner list RPC is called; access error propagates',async()=>{
 const calls=[];const rows=await loadOwnerQuarantine(async(...args)=>{calls.push(args);return {data:fixture()};},company);
 assert.deepEqual(calls,[['myCompanyDocumentQuarantine',{company_id:company}]]);assert.equal(rows.length,1);
 await assert.rejects(loadOwnerQuarantine(async()=>{throw Error('denied');},company),/denied/);
});
test('withdrawal requires exact receipt and supports safe retry',async()=>{
 for(const changed of [true,false]){
  const calls=[];const receipt=await withdrawOwnerQuarantine(async(...args)=>{calls.push(args);return {data:{ok:true,upload_id:upload,state:'withdrawn',changed}};},company,upload);
  assert.deepEqual(calls,[['withdrawCompanyDocumentQuarantine',{company_id:company,upload_id:upload}]]);
  assert.equal(receipt.changed,changed);
 }
 await assert.rejects(withdrawOwnerQuarantine(async()=>({data:{ok:true,upload_id:company,state:'withdrawn',changed:true}}),company,upload));
 await assert.rejects(withdrawOwnerQuarantine(async()=>{throw Error('must not call');},company,'bad'),/Geçersiz/);
});

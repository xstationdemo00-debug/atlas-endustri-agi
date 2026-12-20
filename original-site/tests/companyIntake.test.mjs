import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeIntake, verificationProfileComplete, loadCompanyIntake, submitCompanyIntake } from '../src/lib/companyIntake.js';
const company='74000000-0000-4000-8000-000000000001',receipt='74100000-0000-4000-8000-000000000001';
const empty=()=>({ok:true,company_id:company,intake_status:'no_open_intake',receipt_id:null,submitted_at:null,evidence:[]});
const submitted=()=>({...empty(),intake_status:'submitted',receipt_id:receipt,submitted_at:'2026-12-04T01:00:00Z',evidence:[{type:'vergi_levhasi',state:'ready',content:'private-fixture'},{type:'ticaret_sicil',state:'withdrawn'},{type:'imza_sirkuleri',state:'missing'}]});
test('explicit empty and restricted receipt projection',()=>{
 assert.equal(normalizeIntake(empty(),company).receipt_id,null);
 const r=normalizeIntake(submitted(),company);
 assert.equal(JSON.stringify(r).includes('private-fixture'),false);
 assert.equal(r.evidence[1].state,'withdrawn');
});
test('wrong company, false success, incomplete and duplicated evidence are rejected',()=>{
 for(const patch of [{company_id:receipt},{ok:false},{receipt_id:'bad'},{evidence:[]},{evidence:[...submitted().evidence.slice(0,2),submitted().evidence[0]]}]){
  assert.throws(()=>normalizeIntake({...submitted(),...patch},company));
 }
 assert.throws(()=>normalizeIntake({...empty(),receipt_id:receipt},company));
});
test('profile includes exact server required fields and capability',()=>{
 const profile={name:'Fixture',legal_name:'Fixture AŞ',tax_number:'test',city:'Ankara',phone:'test',email:'fixture@example.invalid',capability_tags:['welding']};
 assert.equal(verificationProfileComplete(profile),true);
 assert.equal(verificationProfileComplete({...profile,name:''}),false);
 assert.equal(verificationProfileComplete({...profile,capability_tags:[' ']}),false);
});
test('only protected owner read RPC, not legacy records',async()=>{
 const calls=[];const r=await loadCompanyIntake(async(...args)=>{calls.push(args);return {data:empty()};},company);
 assert.deepEqual(calls,[['myCompanyVerificationStatus',{company_id:company}]]);assert.equal(r.intake_status,'no_open_intake');
 await assert.rejects(loadCompanyIntake(async()=>{throw Error('denied');},company),/denied/);
});
test('submission accepts real receipt only and distinguishes missing evidence',async()=>{
 for(const changed of [true,false]){
  const calls=[];const r=await submitCompanyIntake(async(...args)=>{calls.push(args);return {data:{ok:true,id:receipt,status:'in_review',changed}};},company);
  assert.deepEqual(calls,[['submitCompanyVerification',{company_id:company}]]);assert.equal(r.changed,changed);
 }
 const rejected=await submitCompanyIntake(async()=>({data:{ok:false,missing_documents:['vergi_levhasi']}}),company);
 assert.deepEqual(rejected,{ok:false,missing_documents:['vergi_levhasi']});
 await assert.rejects(submitCompanyIntake(async()=>({data:{ok:true,id:receipt,status:'verified',changed:true}}),company));
 await assert.rejects(submitCompanyIntake(async()=>({data:{ok:false,missing_documents:['other']}}),company));
});

test('owner corrections contain unique mandatory document types only',()=>{
 const parse=correction_documents=>normalizeIntake({...empty(),correction_documents},company);
 assert.deepEqual(parse(['ticaret_sicil']).correction_documents,['ticaret_sicil']);
 for(const value of [[],null,['other'],['vergi_levhasi','vergi_levhasi']])assert.throws(()=>parse(value));
});

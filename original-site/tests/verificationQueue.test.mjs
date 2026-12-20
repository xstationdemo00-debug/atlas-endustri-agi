import test from 'node:test';
import assert from 'node:assert/strict';
import { returnArgs,returnReceipt,normalizeVerificationQueue, loadVerificationQueue } from '../src/lib/verificationQueue.js';

const fixture=()=>({ok:true,items:[{
 id:'70000000-0000-4000-8000-000000000001',company_id:'70000000-0000-4000-8000-000000000002',
 company_name:'Sentetik firma',city:'Ankara',submitted_at:'2026-12-04T08:00:00Z',
 owner_email:'fixture@example.invalid',storage_key:'private-fixture',
 evidence:[{type:'vergi_levhasi',state:'ready',artifact_id:'private-fixture'},
 {type:'ticaret_sicil',state:'withdrawn'}]
}]});
test('queue projects only allowed fields and missing is not ready',()=>{
 const [item]=normalizeVerificationQueue(fixture());
 assert.deepEqual(Object.keys(item),['id','company_id','company_name','city','submitted_at','evidence']);
 assert.deepEqual(item.evidence,[{type:'vergi_levhasi',state:'ready'},
 {type:'ticaret_sicil',state:'withdrawn'},{type:'imza_sirkuleri',state:'missing'}]);
 assert.equal(JSON.stringify(item).includes('private-fixture'),false);
});
test('empty authorized queue differs from invalid response',()=>{
 assert.deepEqual(normalizeVerificationQueue({ok:true,items:[]}),[]);
 for(const value of [null,{}, {ok:false,items:[]},{ok:true,items:null}])
  assert.throws(()=>normalizeVerificationQueue(value));
});
test('invalid ids, duplicate receipts, bad document states and excessive rows fail closed',()=>{
 for(const patch of [{id:'bad'},{company_id:null},{submitted_at:'invalid'},
 {evidence:[{type:'vergi_levhasi',state:'approved'}]},
 {evidence:[{type:'vergi_levhasi',state:'ready'},{type:'vergi_levhasi',state:'ready'}]}]){
  const data=fixture();Object.assign(data.items[0],patch);
  assert.throws(()=>normalizeVerificationQueue(data));
 }
 const data=fixture();data.items.push({...data.items[0]});
 assert.throws(()=>normalizeVerificationQueue(data));
 assert.throws(()=>normalizeVerificationQueue({ok:true,items:Array(51).fill(fixture().items[0])}));
});
test('only dedicated admin RPC is called; authorization failure propagates',async()=>{
 const calls=[];
 const rows=await loadVerificationQueue(async(...args)=>{calls.push(args);return {data:fixture()};});
 assert.deepEqual(calls,[['adminCompanyVerificationQueue',{}]]);
 assert.equal(rows.length,1);
 await assert.rejects(loadVerificationQueue(async()=>{throw new Error('denied');}),/denied/);
 await assert.rejects(loadVerificationQueue(async()=>({data:{ok:false,items:[]}})));
});

test('return requires confirmation and a receipt bound to both identifiers',()=>{
 const {id,company_id}=fixture().items[0];
 assert.throws(()=>returnArgs({id,company_id}));
 const req=returnArgs({id,company_id,confirm:true});
 assert.deepEqual(req,{p_id:id,p_company_id:company_id,p_confirm:true});
 const receipt={ok:true,id,company_id,state:'returned'};
 assert.equal(returnReceipt(receipt,req).state,'returned');
 for(const patch of [{id:company_id},{company_id:id},{state:'approved'},{private_note:'fixture'}])
  assert.throws(()=>returnReceipt({...receipt,...patch},req));
});

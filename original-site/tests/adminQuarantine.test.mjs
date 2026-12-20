import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeAdminQuarantine, loadAdminQuarantine } from '../src/lib/adminQuarantine.js';
const fixture=()=>({ok:true,items:[{upload_id:'75100000-0000-4000-8000-000000000001',company_id:'75000000-0000-4000-8000-000000000001',company_name:'Sentetik',type:'vergi_levhasi',format:'pdf',size_bytes:5,uploaded_at:'2026-12-04T01:00:00Z',state:'quarantined',content:'private-fixture',uploader_auth_user_id:'private-fixture'}]});
test('projects metadata only',()=>{
 const [row]=normalizeAdminQuarantine(fixture());
 assert.equal(JSON.stringify(row).includes('private-fixture'),false);
 assert.equal(row.state,'quarantined');
 assert.deepEqual(normalizeAdminQuarantine({ok:true,items:[]}),[]);
});
test('fails closed on incorrect status, size, date, duplicate and denied response',()=>{
 for(const patch of [{state:'ready'},{size_bytes:10485761},{size_bytes:0},{uploaded_at:'bad'},{type:'unknown'},{format:'html'},{upload_id:'bad'}]){
  const data=fixture();Object.assign(data.items[0],patch);assert.throws(()=>normalizeAdminQuarantine(data));
 }
 const data=fixture();data.items.push({...data.items[0]});assert.throws(()=>normalizeAdminQuarantine(data));
 assert.throws(()=>normalizeAdminQuarantine({ok:false,items:[]}));
});
test('calls only protected read endpoint',async()=>{
 const calls=[];const rows=await loadAdminQuarantine(async(...args)=>{calls.push(args);return {data:fixture()};});
 assert.deepEqual(calls,[['adminCompanyDocumentQuarantine',{}]]);assert.equal(rows.length,1);
 await assert.rejects(loadAdminQuarantine(async()=>{throw Error('denied');}),/denied/);
});

test('scan status never upgrades quarantine or exposes scanner metadata',()=>{
 for(const scan_state of ['pending','clear','blocked','error']){
  const data=fixture();
  Object.assign(data.items[0],{scan_state,digest:'hidden'});
  const [row]=normalizeAdminQuarantine(data);
  assert.equal(row.scan_state,scan_state);
  assert.equal(row.state,'quarantined');
  assert.equal('digest' in row,false);
 }
 const data=fixture();
 data.items[0].scan_state='approved';
 assert.throws(()=>normalizeAdminQuarantine(data));
});

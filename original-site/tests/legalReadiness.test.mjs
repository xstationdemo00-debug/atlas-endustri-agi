import test from 'node:test';
import assert from 'node:assert/strict';
import {legalReadinessRows,legalReadinessSummary} from '../src/lib/legalReadiness.js';
import {legalReviewRefreshed} from '../src/lib/legalReadinessMutation.js';
test('legal preview rejects malformed records and unsafe links',()=>{
 assert.throws(()=>legalReadinessRows({items:[]}));
 assert.throws(()=>legalReadinessRows([null]));
 for(const url of ['javascript:alert(1)','http://example.test','https://user:pass@example.test']){
  assert.equal(legalReadinessRows([{id:'fixture',title:'Test',official_url:url}])[0].official_url,'');
 }
 assert.equal(legalReadinessRows([{id:'fixture',title:'Test',official_url:'https://example.test/'}])[0].official_url,'https://example.test/');
});
test('reported completion does not remove critical requirements',()=>{
 assert.deepEqual(legalReadinessSummary([{priority:'critical',status:'done'},{priority:'critical',status:'not_applicable'}]),{total:2,reportedDone:1,critical:2});
});
test('preview projects only display fields and fails closed on unknown values',()=>{
 const [row]=legalReadinessRows([{id:'fixture',title:'Test',status:'approved',priority:'unknown',blocks_paid_operations:false,storage_key:'synthetic-secret',owner_id:'fixture-owner',notes:{unexpected:true}}]);
 assert.deepEqual(row,{id:'fixture',review_version:null,title:'Test',category:'',description:'',responsible:'',notes:'',official_url:'',priority:'critical',status:'todo',blocks_paid_operations:true});
});
test('critical and uncertain flags remain blocking even if reported done',()=>{
 const rows=legalReadinessRows([{id:'a',title:'A',priority:'critical',status:'done',blocks_paid_operations:false},{id:'b',title:'B',priority:'normal',blocks_paid_operations:'false'},{id:'c',title:'C',priority:'normal',blocks_paid_operations:false}]);
 assert.deepEqual(rows.map(x=>x.blocks_paid_operations),[true,true,false]);
 assert.equal(legalReadinessSummary(rows).critical,1);
});
test('duplicate and blank identifiers are rejected',()=>{
 for(const rows of [[{id:' ',title:'Test'}],[{id:'a',title:' '}],[{id:'a',title:'A'},{id:'a',title:'B'}]])assert.throws(()=>legalReadinessRows(rows));
});

test('only editable stages with genuine version are projected for editing',()=>{
 const id='77900000-0000-4000-8000-000000000001',stamp='2026-12-11T08:00:00.123456+00:00';
 const base={id,title:'Fixture',updated_date:stamp,priority:'critical',blocks_paid_operations:true};
 for(const status of ['todo','in_review','in_progress'])assert.equal(legalReadinessRows([{...base,status}])[0].review_version,stamp);
 for(const status of ['done','not_applicable','approved',null])assert.equal(legalReadinessRows([{...base,status,review_version:stamp}])[0].review_version,null);
 assert.equal(legalReadinessRows([{...base,status:'todo',updated_date:'invalid'}])[0].review_version,null);
 assert.equal(legalReadinessRows([{...base,id:'fake',status:'todo'}])[0].review_version,null);
});
test('refreshed record must match server receipt and preserve critical block',()=>{
 const id='77900000-0000-4000-8000-000000000001',stamp='2026-12-11T08:00:00.123456+00:00';
 const rows=legalReadinessRows([{id,title:'Fixture',updated_date:stamp,status:'in_review',priority:'critical',blocks_paid_operations:false}]);
 assert.equal(rows[0].blocks_paid_operations,true);
 const receipt={id,stage:'in_review',updated_at:stamp,changed:true};
 assert.equal(legalReviewRefreshed(rows,receipt),true);
 for(const patch of [{id:'other'},{stage:'todo'},{updated_at:'2026-12-11T08:00:00.123457+00:00'}])assert.equal(legalReviewRefreshed(rows,{...receipt,...patch}),false);
 assert.equal(legalReviewRefreshed([],receipt),false);
});

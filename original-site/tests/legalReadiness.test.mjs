import test from 'node:test';
import assert from 'node:assert/strict';
import {legalReadinessRows,legalReadinessSummary} from '../src/lib/legalReadiness.js';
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
 assert.deepEqual(row,{id:'fixture',title:'Test',category:'',description:'',responsible:'',notes:'',official_url:'',priority:'critical',status:'todo',blocks_paid_operations:true});
});
test('critical and uncertain flags remain blocking even if reported done',()=>{
 const rows=legalReadinessRows([{id:'a',title:'A',priority:'critical',status:'done',blocks_paid_operations:false},{id:'b',title:'B',priority:'normal',blocks_paid_operations:'false'},{id:'c',title:'C',priority:'normal',blocks_paid_operations:false}]);
 assert.deepEqual(rows.map(x=>x.blocks_paid_operations),[true,true,false]);
 assert.equal(legalReadinessSummary(rows).critical,1);
});
test('duplicate and blank identifiers are rejected',()=>{
 for(const rows of [[{id:' ',title:'Test'}],[{id:'a',title:' '}],[{id:'a',title:'A'},{id:'a',title:'B'}]])assert.throws(()=>legalReadinessRows(rows));
});

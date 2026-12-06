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

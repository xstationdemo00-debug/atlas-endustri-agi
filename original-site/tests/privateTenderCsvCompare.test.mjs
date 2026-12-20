import test from 'node:test';
import assert from 'node:assert/strict';
import {csvCompareReceipt} from '../src/lib/privateTenderSourceActions.js';
const id="76900000-0000-4000-8000-000000000001",fixture={"ok":true,"draft_id":"76900000-0000-4000-8000-000000000001","state":"consistent","source_count":2,"draft_count":2};
test('distinct CSV comparison outcomes',()=>{assert.equal(csvCompareReceipt(fixture,id,2).state,'consistent');assert.equal(csvCompareReceipt({...fixture,state:'different',source_count:2},id,2).state,'different');assert.equal(csvCompareReceipt({...fixture,state:'different',source_count:1},id,2).source_count,1);assert.equal(csvCompareReceipt({...fixture,state:'no_source',source_count:null},id,2).source_count,null);});
test('reject invalid CSV receipt or approval',()=>{for(const v of [null,{...fixture,source_count:1},{...fixture,state:'approved'},{...fixture,draft_id:'bad'},{...fixture,draft_count:3},{...fixture,source_text:'secret'},{...fixture,state:'no_source'},{...fixture,state:'different',source_count:0},{...fixture,source_count:201}])assert.throws(()=>csvCompareReceipt(v,id,2));assert.throws(()=>csvCompareReceipt(fixture,id,0));});

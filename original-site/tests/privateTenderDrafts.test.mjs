import test from 'node:test';
import assert from 'node:assert/strict';
import {normalizeDraftList,normalizeDraftDetail,draftDetailArgs,draftCreateArgs,normalizeDraftReceipt} from '../src/lib/privateTenderDrafts.js';
const id='76000000-0000-4000-8000-000000000001';
const row={id,title:'Fixture',created_at:'2026-12-04T00:00:00Z',state:'draft',item_count:1};
const item={position_no:1,code:'A.01',description:'Fixture',unit:'kg',quantity:1,review_status:'pending'};
const detail={ok:true,...row,items:[item]};
test('list and detail project valid draft only',()=>{assert.deepEqual(normalizeDraftList({ok:true,items:[row]}),[row]);assert.deepEqual(normalizeDraftList({ok:true,items:[]}),[]);assert.deepEqual(normalizeDraftDetail(detail,id),{...row,items:[item]});assert.deepEqual(draftDetailArgs(id),{p_id:id});});
test('list rejects invalid and duplicate receipts',()=>{for(const v of [null,{ok:false,items:[]},{ok:true,items:[row,row]},{ok:true,items:[{...row,creator_auth_user_id:'fixture'}]},{ok:true,items:[{...row,state:'approved'}]}])assert.throws(()=>normalizeDraftList(v));});
test('detail rejects mismatches, extra fields and approval',()=>{for(const v of [{...detail,id:'76000000-0000-4000-8000-000000000002'},{...detail,item_count:2},{...detail,items:[{...item,review_status:'confirmed'}]},{...detail,items:[{...item,unit_price:2}]},{...detail,items:[{...item,quantity:'1'}]}])assert.throws(()=>normalizeDraftDetail(v,id));assert.throws(()=>draftDetailArgs('bad'));});

test('create args strip only preview metadata and preserve request id',()=>{assert.deepEqual(draftCreateArgs(id,' Fixture ',[item]),{p_request_id:id,p_title:'Fixture',p_items:[{code:'A.01',description:'Fixture',unit:'kg',quantity:1}]});});
test('create rejects approval, extra fields, duplicate and invalid quantities',()=>{for(const x of [{...item,review_status:'approved'},{...item,unit_price:1},{...item,quantity:0},{...item,quantity:1.1234567},{...item,position_no:2}])assert.throws(()=>draftCreateArgs(id,'Fixture',[x]));assert.throws(()=>draftCreateArgs(id,'Fixture',[item,{...item,position_no:2,code:'a.01'}]));assert.throws(()=>draftCreateArgs('bad','Fixture',[item]));assert.throws(()=>draftCreateArgs(id,'',[item]));assert.throws(()=>draftCreateArgs(id,'Fixture',[]));});
test('receipt accepts idempotent retry but not approval or mismatched count',()=>{const v={ok:true,id,state:'draft',item_count:1,changed:true};assert.equal(normalizeDraftReceipt(v,1).changed,true);assert.equal(normalizeDraftReceipt({...v,changed:false},1).changed,false);for(const x of [{...v,state:'published'},{...v,item_count:2},{...v,changed:'true'},{...v,source_url:'fixture'},null])assert.throws(()=>normalizeDraftReceipt(x,1));});

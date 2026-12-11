import test from 'node:test';
import assert from 'node:assert/strict';
import {legalReviewArgs,legalReviewReceipt} from '../src/lib/legalReadinessMutation.js';
const id='77900000-0000-4000-8000-000000000001';
const stamp='2026-12-11T08:00:00.123456+00:00';
test('only review stages and explicit confirmation are accepted',()=>{
 for(const stage of ['todo','in_review','in_progress'])assert.equal(legalReviewArgs(id,stamp,stage,true).p_stage,stage);
 for(const stage of ['done','not_applicable','approved',null])assert.throws(()=>legalReviewArgs(id,stamp,stage,true));
 for(const confirm of [false,null,1,'true'])assert.throws(()=>legalReviewArgs(id,stamp,'in_review',confirm));
});
test('version precision is preserved and invalid identifiers and versions fail',()=>{
 assert.equal(legalReviewArgs(id,stamp,'todo',true).p_expected_updated_at,stamp);
 for(const bad of ['',null,'infinity','2026-12-11'])assert.throws(()=>legalReviewArgs(id,bad,'todo',true));
 assert.throws(()=>legalReviewArgs('invalid',stamp,'todo',true));
});
test('only matching successful receipts are projected',()=>{
 const args=legalReviewArgs(id,stamp,'in_review',true);
 const valid={ok:true,id,stage:'in_review',updated_at:stamp,changed:true};
 assert.deepEqual(legalReviewReceipt({...valid,secret:'fixture'},args),{id,stage:'in_review',updated_at:stamp,changed:true});
 for(const patch of [{ok:false},{id:'other'},{stage:'done'},{updated_at:null},{changed:1}])assert.throws(()=>legalReviewReceipt({...valid,...patch},args));
 assert.equal(legalReviewReceipt({...valid,changed:false},args).changed,false);
});

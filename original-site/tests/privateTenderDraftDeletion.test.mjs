import test from 'node:test';
import assert from 'node:assert/strict';
import {normalizeDraftDeletion} from '../src/lib/privateTenderDrafts.js';
const id="77100000-0000-4000-8000-000000000001",fixture={"ok":true,"draft_id":"77100000-0000-4000-8000-000000000001","state":"deleted","removed_sources":2,"removed_technical":true,"changed":true};
test('accepts deletion and owner retry receipts',()=>{assert.equal(normalizeDraftDeletion(fixture,id).changed,true);assert.equal(normalizeDraftDeletion({...fixture,changed:false},id).changed,false);});
test('rejects invalid deletion receipts and unexpected private content',()=>{for(const v of [null,{...fixture,draft_id:'bad'},{...fixture,state:'approved'},{...fixture,removed_sources:3},{...fixture,removed_sources:-1},{...fixture,removed_technical:1},{...fixture,changed:'true'},{...fixture,source_text:'secret'}])assert.throws(()=>normalizeDraftDeletion(v,id));});

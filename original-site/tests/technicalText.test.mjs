import test from 'node:test';
import assert from 'node:assert/strict';
import { matchTechnicalText } from '../src/lib/technicalText.js';
const items=[{code:'GASKI.BO.01',review_status:'confirmed'},{code:'A.02'},{code:'A.020'}];
test('exact code, Turkish I, CRLF and source lines',()=>{
 const text='\uFEFFGASKİ.BO.01\r\nÇelik imalat\r\n[POZ: a.02]\r\nKaynak şartı';
 const r=matchTechnicalText(text,items);
 assert.equal(r.matched_to_items,2);
 assert.equal(r.matches[0].source_line,1);
 assert.equal(r.matches[1].source_line,3);
 assert.equal(r.matches[0].source_text,'Çelik imalat');
 assert.equal(r.matches[0].review_status,'pending');
 assert.deepEqual(r.missing_item_codes,['A.020']);
 assert.equal(items[0].review_status,'confirmed');
});
test('duplicates never match and unmatched codes are reported',()=>{
 const r=matchTechnicalText('[POZ: A.02]\nBir\n[POZ: a.02]\nİki\n[POZ: Z.99]\nDiğer',items);
 assert.equal(r.matched_to_items,0);
 assert.deepEqual(r.duplicate_source_codes,['A.02']);
 assert.deepEqual(r.unmatched_codes,['Z.99']);
 assert.deepEqual(r.missing_item_codes,items.map(x=>x.code));
});
test('invalid input fails closed',()=>{
 for(const bad of ['başlıksız','[POZ: A.02]','[POZ: ???]\nMetin','[POZ: A.02]\n\u0000','[POZ: A.02]\n'+'x'.repeat(10001)]){
  assert.throws(()=>matchTechnicalText(bad,items));
 }
 assert.throws(()=>matchTechnicalText('[POZ: A.02]\nMetin',[{code:'A.02'},{code:'a.02'}]));
 assert.throws(()=>matchTechnicalText('[POZ: A.02]\nMetin',[]));
});
test('bounded input and section count',()=>{
 assert.throws(()=>matchTechnicalText('x'.repeat(1000001),items));
 assert.throws(()=>matchTechnicalText(Array.from({length:201},(_,i)=>'[POZ: X.'+i+']\nTarif').join('\n'),items));
});

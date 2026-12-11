import test from 'node:test';
import assert from 'node:assert/strict';
import { parseTenderCsv } from '../src/lib/tenderCsv.js';
const header='poz_kodu;aciklama;birim;miktar\n';
test('Turkish decimals, quoted delimiters, CRLF and BOM',()=>{
 const rows=parseTenderCsv('\uFEFF'+header.replace('\n','\r\n')+'GASKI.BO.01;"Çelik; ""profil""";kg;12,5\r\nA.02;Montaj;adet;2');
 assert.deepEqual(rows,[{position_no:1,code:'GASKI.BO.01',description:'Çelik; "profil"',unit:'kg',quantity:12.5,review_status:'pending'},{position_no:2,code:'A.02',description:'Montaj',unit:'adet',quantity:2,review_status:'pending'}]);
});
test('comma CSV supports quoted text and dot decimals',()=>{
 const rows=parseTenderCsv('poz_kodu,aciklama,birim,miktar\nA.1,"Kaynak, montaj",m,0.125');
 assert.equal(rows[0].quantity,0.125);assert.equal(rows[0].description,'Kaynak, montaj');
});
test('invalid content fails atomically',()=>{
 for(const line of ['A;Test;kg;0','A;Test;kg;-1','A;Test;kg;1.234,56','A;Test;kg;NaN','A;Test;kg;1e3','A;Test;kg;1;2','A;Test;kg','A;"bad;kg;1','A;"bad"x;kg;1','A;Test;kg;1\n a;Other;kg;2','A;Test;\u0000;2','=CMD;Test;kg;1']){
  assert.throws(()=>parseTenderCsv(header+line),line);
 }
 assert.throws(()=>parseTenderCsv(header));
 assert.throws(()=>parseTenderCsv('code,desc,unit,qty\nA,a,kg,2'));
});
test('row and input limits',()=>{
 assert.throws(()=>parseTenderCsv(header+Array.from({length:201},(_,i)=>'A'+i+';Test;kg;1').join('\n')));
 assert.throws(()=>parseTenderCsv('x'.repeat(1000001)));
});

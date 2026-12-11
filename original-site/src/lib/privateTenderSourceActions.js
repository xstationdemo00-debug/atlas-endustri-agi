const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const exact=(v,ks)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===ks.length&&ks.every(k=>Object.hasOwn(v,k));
export function sourceByteCount(text){
 if(typeof text!=='string'||!text.trim()||text.length>1000000||/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f\ufffd]/.test(text))throw new Error('Geçersiz kaynak metni.');
 let bytes=0;
 for(const ch of text){const cp=ch.codePointAt(0);if(cp>=0xd800&&cp<=0xdfff)throw new Error('Geçersiz UTF-8 metni.');bytes+=cp<128?1:cp<2048?2:cp<65536?3:4;if(bytes>1000000)throw new Error('Kaynak metni 1 MB sınırını aşıyor.');}
 return bytes;
}
export function sourceArgs(id,kind,text){
 if(!uuid(id)||!['quantity_csv','technical_txt'].includes(kind))throw new Error('Geçersiz kaynak türü veya taslak.');
 sourceByteCount(text);
 return {p_draft_id:id,p_kind:kind,p_text:text};
}
export function sourceReceipt(v,id,kind,bytes){
 if(!exact(v,['ok','draft_id','source_kind','byte_count','state','changed'])||v.ok!==true||!uuid(id)||v.draft_id!==id||!['quantity_csv','technical_txt'].includes(kind)||v.source_kind!==kind||!Number.isInteger(bytes)||bytes<1||bytes>1000000||v.byte_count!==bytes||v.state!=='pending_review'||typeof v.changed!=='boolean')throw new Error('Kaynak makbuzu doğrulanamadı.');
 return {draft_id:id,source_kind:kind,byte_count:bytes,state:v.state,changed:v.changed};
}
export function matchReceipt(v,id,itemCount){
 const keys=['ok','draft_id','state','changed','clauses_found','matched_to_items','unmatched_count','duplicate_count','missing_count'];
 const counts=['clauses_found','matched_to_items','unmatched_count','duplicate_count','missing_count'];
 if(!exact(v,keys)||v.ok!==true||!uuid(id)||v.draft_id!==id||v.state!=='pending_review'||typeof v.changed!=='boolean'||!Number.isInteger(itemCount)||itemCount<1||itemCount>200||counts.some(k=>!Number.isInteger(v[k])||v[k]<0||v[k]>200)||v.clauses_found<1||v.matched_to_items+v.missing_count!==itemCount||v.matched_to_items+v.unmatched_count+2*v.duplicate_count>v.clauses_found)throw new Error('Eşleştirme makbuzu doğrulanamadı.');
 return Object.fromEntries(keys.filter(k=>k!=='ok').map(k=>[k,v[k]]));
}
export function csvCompareReceipt(v,id,itemCount){
 if(!exact(v,['ok','draft_id','state','source_count','draft_count'])||v.ok!==true||!uuid(id)||v.draft_id!==id||!Number.isInteger(itemCount)||itemCount<1||itemCount>200||v.draft_count!==itemCount||!['no_source','consistent','different'].includes(v.state))throw new Error('CSV karşılaştırma sonucu doğrulanamadı.');
 if(v.state==='no_source'?v.source_count!==null:(!Number.isInteger(v.source_count)||v.source_count<1||v.source_count>200||(v.state==='consistent'&&v.source_count!==itemCount)))throw new Error('CSV kalem sayısı doğrulanamadı.');
 return {state:v.state,source_count:v.source_count,draft_count:v.draft_count};
}

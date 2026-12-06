const exact=(v,ks)=>v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).length===ks.length&&ks.every(k=>Object.hasOwn(v,k));
const validCode=v=>typeof v==="string"&&/^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$/.test(v);
export function normalizePrivateTechnical(v,id,items){
 const fail=()=>{throw new Error('Özel teknik sonuç doğrulanamadı.');};
 if(typeof id!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||!Array.isArray(items)||items.length<1||items.length>200||!exact(v,['ok','draft_id','state','sources','result'])||v.ok!==true||v.draft_id!==id||!Array.isArray(v.sources)||v.sources.length>2)fail();
 const codes=new Map();
 for(const x of items){if(!validCode(x?.code)||codes.has(x.code.toUpperCase()))fail();codes.set(x.code.toUpperCase(),x.code);}
 const kinds=new Set();
 const sources=v.sources.map(x=>{if(!exact(x,['kind','byte_count','state'])||!['quantity_csv','technical_txt'].includes(x.kind)||kinds.has(x.kind)||!Number.isInteger(x.byte_count)||x.byte_count<1||x.byte_count>1000000||x.state!=='pending_review')fail();kinds.add(x.kind);return {...x};});
 if(v.state==='not_run'&&v.result===null)return {state:v.state,sources,result:null};
 const z=v.result;
 if(v.state!=='pending_review'||!kinds.has('technical_txt')||!exact(z,['clauses_found','matches','unmatched_codes','duplicate_source_codes','missing_item_codes'])||!Number.isInteger(z.clauses_found)||z.clauses_found<1||z.clauses_found>200||!Array.isArray(z.matches)||z.matches.length>items.length)fail();
 const unique=(list,canonical)=>{if(!Array.isArray(list)||list.length>200)fail();const seen=new Set();for(const x of list){if(!validCode(x)||(canonical&&x!==x.toUpperCase())||seen.has(x.toUpperCase()))fail();seen.add(x.toUpperCase());}return seen;};
 const duplicates=unique(z.duplicate_source_codes,true),unmatched=unique(z.unmatched_codes,true),missing=unique(z.missing_item_codes,false);
 const matched=new Set();let lastLine=0;
 const matches=z.matches.map(x=>{
  if(!exact(x,['code','source_section','source_text','source_line','review_status'])||!validCode(x.code)||codes.get(x.code.toUpperCase())!==x.code||x.source_section!==x.code.toUpperCase()||matched.has(x.source_section)||duplicates.has(x.source_section)||typeof x.source_text!=='string'||!x.source_text.trim()||[...x.source_text].length>10000||!Number.isInteger(x.source_line)||x.source_line<=lastLine||x.source_line>20000||x.review_status!=='pending')fail();
  matched.add(x.source_section);lastLine=x.source_line;return {...x};
 });
 for(const x of unmatched)if(codes.has(x)||duplicates.has(x))fail();
 for(const x of z.missing_item_codes)if(codes.get(x.toUpperCase())!==x||matched.has(x.toUpperCase()))fail();
 for(const key of codes.keys())if(!matched.has(key)&&!missing.has(key))fail();
 if(matches.length+unmatched.size+2*duplicates.size>z.clauses_found)fail();
 return {state:v.state,sources,result:{clauses_found:z.clauses_found,matches,unmatched_codes:[...z.unmatched_codes],duplicate_source_codes:[...z.duplicate_source_codes],missing_item_codes:[...z.missing_item_codes]}};
}

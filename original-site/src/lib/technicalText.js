export function technicalCode(value){
 if(typeof value!=='string')throw new Error('Poz kodu geçersiz.');
 const code=value.trim().replace(/İ/g,'I').replace(/ı/g,'i');
 if(!/^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$/.test(code))throw new Error('Poz kodu geçersiz.');
 return code.toUpperCase();
}

export function matchTechnicalText(source,items){
 const fail=msg=>{throw new Error(msg);};
 if(typeof source!=='string'||!source.trim()||source.length>1000000||/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\ufffd]/.test(source))fail('Teknik metin boş, çok büyük veya geçersiz.');
 if(!Array.isArray(items)||!items.length||items.length>200)fail('Önce geçerli ihale cetvelini seçin.');
 const itemCodes=new Map();
 for(const item of items){
  const key=technicalCode(item?.code);
  if(itemCodes.has(key))fail('Cetvelde belirsiz poz kodu: '+key);
  itemCodes.set(key,item.code);
 }
 const sections=new Map(),duplicates=new Set();
 let current=null,count=0;
 const flush=()=>{
  if(!current)return;
  const body=current.lines.join('\n').trim();
  if(!body)fail('Boş teknik tarif: '+current.code);
  if(body.length>10000)fail('Teknik tarif çok uzun: '+current.code);
  if(sections.has(current.code))duplicates.add(current.code);
  else sections.set(current.code,{text:body,source_line:current.source_line});
  current=null;
 };
 const lines=source.replace(/^\uFEFF/,'').replace(/\r\n?/g,'\n').split('\n');
 if(lines.length>20000)fail('Teknik metin satır sınırını aşıyor.');
 for(let index=0;index<lines.length;index++){
  const line=lines[index],trimmed=line.trim();
  const explicit=/^\[POZ:\s*([A-Za-z0-9İı][A-Za-z0-9İı._/-]{0,59})\s*\]$/i.exec(trimmed);
  const gask=/^(GASK[Iİıi]\.BO\.[0-9]{1,6})$/i.exec(trimmed);
  if(explicit||gask){
   flush();
   if(++count>200)fail('En fazla 200 teknik tarif önizlenebilir.');
   current={code:technicalCode((explicit||gask)[1]),source_line:index+1,lines:[]};
  }else if(/^\[POZ\s*:/i.test(trimmed)){
   fail('Geçersiz poz başlığı, satır '+(index+1));
  }else if(current){
   current.lines.push(line);
  }
 }
 flush();
 if(!count)fail('Teknik tarif başlığı bulunamadı.');
 const matches=[],unmatched=[],missing=[];
 for(const [code,section] of sections){
  if(duplicates.has(code))continue;
  if(!itemCodes.has(code)){unmatched.push(code);continue;}
  matches.push({code:itemCodes.get(code),source_section:code,source_text:section.text,source_line:section.source_line,review_status:'pending'});
 }
 for(const [code,original] of itemCodes)if(!sections.has(code)||duplicates.has(code))missing.push(original);
 return {clauses_found:count,matched_to_items:matches.length,matches,unmatched_codes:unmatched,duplicate_source_codes:[...duplicates],missing_item_codes:missing};
}

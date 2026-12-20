export function parseTenderCsv(source){
 const fail=msg=>{throw new Error(msg);};
 if(typeof source!=='string'||!source.length||source.length>1000000||/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\ufffd]/.test(source))fail('CSV metni boş, çok büyük veya geçersiz.');
 const text=source.replace(/^\uFEFF/,'').replace(/\r\n/g,'\n').replace(/\r/g,'\n');
 const first=text.split('\n',1)[0];
 const delim=first.includes(';')?';':',';
 const rows=[];let row=[],field='',quoted=false,closed=false;
 const pushField=()=>{row.push(field);field='';closed=false;if(row.length>4)fail('CSV satırı dört sütun içermeli.');};
 const pushRow=()=>{pushField();if(row.some(x=>x.trim()))rows.push(row);row=[];if(rows.length>201)fail('En fazla 200 iş kalemi önizlenebilir.');};
 for(let i=0;i<text.length;i++){
  const c=text[i];
  if(quoted){
   if(c==='"'){if(text[i+1]==='"'){field+='"';i++;}else{quoted=false;closed=true;}}
   else field+=c;
  }else if(c===delim){pushField();}
  else if(c==='\n'){pushRow();}
  else if(c==='"'&&!closed&&field===''){quoted=true;}
  else if(c==='"'||closed){fail('Geçersiz CSV tırnak yapısı.');}
  else field+=c;
  if(field.length>2000)fail('CSV alanı çok uzun.');
 }
 if(quoted)fail('Kapanmamış CSV tırnağı.');
 if(field!==''||row.length||closed)pushRow();
 if(rows.length<2||rows[0].map(x=>x.trim().toLowerCase()).join('|')!=='poz_kodu|aciklama|birim|miktar')fail('Başlık poz_kodu, aciklama, birim, miktar sırasıyla olmalı ve en az bir kalem bulunmalı.');
 const codes=new Set();
 return rows.slice(1).map((cells,index)=>{
  if(cells.length!==4)fail('Satır '+(index+2)+': dört alan gerekli.');
  const [code,description,unit,raw]=cells.map(x=>x.trim());
  if(!/^[A-Za-z0-9][A-Za-z0-9._/-]{0,59}$/.test(code)||!description||description.length>1000||!unit||unit.length>12||/[\n\t]/.test(unit))fail('Satır '+(index+2)+': geçersiz poz, açıklama veya birim.');
  const key=code.toUpperCase();
  if(codes.has(key))fail('Tekrarlanan poz kodu: '+code);
  codes.add(key);
  const number=delim===';'?raw.replace(',','.'):raw;
  if(!/^\d{1,9}(?:\.\d{1,6})?$/.test(number)||!(Number(number)>0))fail('Satır '+(index+2)+': miktar pozitif ve binlik ayırıcı olmadan yazılmalı.');
  return {position_no:index+1,code,description,unit,quantity: Number(number),review_status:'pending'};
 });
}

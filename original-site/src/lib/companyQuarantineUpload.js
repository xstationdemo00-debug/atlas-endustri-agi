const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const exact=(v,ks)=>v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===ks.length&&ks.every(k=>Object.hasOwn(v,k));
function encodeBytes(bytes){
 const alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';let out='',chunk='';
 for(let i=0;i<bytes.length;i+=3){const a=bytes[i],b=bytes[i+1]||0,c=bytes[i+2]||0;chunk+=alphabet[a>>2]+alphabet[((a&3)<<4)|(b>>4)]+(i+1<bytes.length?alphabet[((b&15)<<2)|(c>>6)]:'=')+(i+2<bytes.length?alphabet[c&63]:'=');if(chunk.length>=8192){out+=chunk;chunk='';}}
 return out+chunk;
}
export function quarantineUploadArgs(companyId,type,bytes){
 const types=['vergi_levhasi','ticaret_sicil','imza_sirkuleri','faaliyet_belgesi','kalite_belgesi','isg_belgesi','diger'];
 if(!uuid(companyId)||!types.includes(type)||!(bytes instanceof Uint8Array)||bytes.length<1||bytes.length>10485760)throw Error('Geçersiz belge.');
 const has=(arr,offset=0)=>arr.every((x,i)=>bytes[offset+i]===x);
 if(!(has([37,80,68,70,45])||has([137,80,78,71,13,10,26,10])||has([255,216,255])||(has([82,73,70,70])&&has([87,69,66,80],8))))throw Error('Desteklenmeyen dosya imzası.');
 return {p_company_id:companyId,p_document_type:type,p_content_base64:encodeBytes(bytes)};
}
export function quarantineUploadReceipt(v,size){if(!exact(v,['ok','upload_id','state','size_bytes','changed'])||v.ok!==true||!uuid(v.upload_id)||v.state!=='quarantined'||!Number.isInteger(size)||size<1||size>10485760||v.size_bytes!==size||typeof v.changed!=='boolean')throw Error('Karantina makbuzu doğrulanamadı.');return {upload_id:v.upload_id,state:v.state,size_bytes:size,changed:v.changed};}

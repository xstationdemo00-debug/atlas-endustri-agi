export function sessionUser(result){
 if(result?.error)throw Error('Oturum doğrulanamadı.');
 const u=result?.data?.user||result?.user||null;
 if(!u)return null;
 if(typeof u.id!=='string'||!u.id||u.id.length>256||u.emailVerified!==true||u.banned===true)throw Error('Doğrulanmış hesap gerekli.');
 return u;
}
export function tokenSubject(token){
 if(typeof token!=='string'||token.length>32768)throw Error('Güvenli erişim belirteci alınamadı.');
 const parts=token.split('.');
 if(parts.length!==3||parts.some(x=>!x||!/^[A-Za-z0-9_-]+$/.test(x))||parts[1].length%4===1)throw Error('Geçersiz erişim belirteci.');
 // Decode only the payload for an identity consistency check. This does not verify signatures.
 const alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';let buffer=0,bits=0,encoded='';
 for(const c of parts[1]){buffer=(buffer<<6)|alphabet.indexOf(c);bits+=6;if(bits>=8){bits-=8;encoded+='%'+((buffer>>bits)&255).toString(16).padStart(2,'0');buffer&=(1<<bits)-1;}}
 if(bits&&buffer!==0)throw Error('Geçersiz erişim belirteci.');
 let value;try{value=JSON.parse(decodeURIComponent(encoded));}catch{throw Error('Geçersiz erişim belirteci.');}
 if(typeof value?.sub!=='string'||!value.sub||value.sub.length>256)throw Error('Geçersiz erişim kimliği.');
 return value.sub;
}
export async function boundCredentials(client,expectedUserId){
 if(!client||typeof client.getSession!=='function'||typeof client.getJWTToken!=='function')throw Error('Kimlik doğrulama bağlantısı kurulamadı.');
 const before=sessionUser(await client.getSession());
 if(!before||expectedUserId!==undefined&&before.id!==expectedUserId)throw Error('Oturum değişti; işlemi yeniden başlatın.');
 const result=await client.getJWTToken();
 if(result?.error)throw Error('Güvenli erişim belirteci alınamadı.');
 const token=typeof result==='string'?result:result?.data?.token||result?.token;
 if(tokenSubject(token)!==before.id)throw Error('Oturum ve erişim kimliği uyuşmuyor.');
 return {token,userId:before.id};
}
export function sessionEpoch(){
 let generation=0,loggingOut=false;
 return {start(){return loggingOut?null:++generation;},current(n){return n!==null&&n===generation&&!loggingOut;},beginLogout(){loggingOut=true;return ++generation;},endLogout(n){if(n!==generation)return false;loggingOut=false;return true;}};
}

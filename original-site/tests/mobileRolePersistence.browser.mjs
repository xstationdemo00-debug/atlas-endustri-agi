import assert from 'node:assert/strict';
import {chromium} from 'playwright';
const origin='http://127.0.0.1:4175',bridge='http://127.0.0.1:8769';
const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM_PATH||undefined});
const token=id=>'e30.'+Buffer.from(JSON.stringify({sub:id})).toString('base64url')+'.Zml4dHVyZQ';
const calls=[];
async function newPage(id){
 const page=await browser.newPage({viewport:{width:390,height:844},isMobile:true,serviceWorkers:'block'});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.route('**/*',async route=>{
  const request=route.request(),u=new URL(request.url());
  if(u.origin!==origin)return route.abort();
  // Substitute only the authentication module, never the application adapter or SQL.
  if(u.pathname==='/src/lib/neonAuthClient.js'){
   const user={id,email:id+'@example.invalid',name:id,emailVerified:true};
   return route.fulfill({contentType:'application/javascript',body:
    'export const neonAuth={getSession:async()=>({data:{user:'+JSON.stringify(user)+'}}),getJWTToken:async()=>({data:{token:'+JSON.stringify(token(id))+'}}),signOut:async()=>({data:{success:true}})};export function authFailure(r){if(r?.error)throw Error("fixture");return r?.data??r;}'});
  }
  if(u.pathname.startsWith('/test-data/')){
   const path=u.pathname.slice('/test-data'.length);
   if(!path.startsWith('/rpc/'))return route.fulfill({status:403,json:{message:'Fixture endpoint disabled'}});
   const authorization=request.headers()['authorization']||'';
   assert.equal(authorization,'Bearer '+token(id));
   const response=await fetch(bridge+path,{method:request.method(),headers:{authorization,'content-type':'application/json'},body:request.postData()});
   calls.push({id,path,status:response.status,body:request.postDataJSON()});
   return route.fulfill({status:response.status,contentType:'application/json',body:await response.text()});
  }
  return route.continue();
 });
 return {page,errors};
}
async function visit(page,path){await page.goto(origin+'/?fixture='+encodeURIComponent(path)+'#'+path);await page.getByRole('button',{name:'Menüyü aç'}).waitFor();}
async function visible(page,text){await page.getByText(text,{exact:true}).waitFor();}
async function emptyNotes(page){await visible(page,'Özel belge notu yok');}
try{
 const a=await newPage('fixture-admin'),b=await newPage('fixture-admin-b'),m=await newPage('fixture-member'),other=await newPage('fixture-member-b');
 await visit(a.page,'/verimlilik-pilotu');
 await a.page.getByRole('button',{name:'Örnek yükle'}).click();
 await a.page.getByLabel('Proje / pilot adı *',{exact:true}).fill('CI efficiency draft');
 await a.page.getByRole('button',{name:'Pilot taslağı kaydet'}).click();
 await a.page.getByRole('status').filter({hasText:'Pilot taslağı kaydedildi'}).waitFor();
 await visit(a.page,'/verimlilik-pilotu');
 await a.page.getByRole('button',{name:'Kaydı incele / düzenle'}).waitFor();
 await a.page.getByRole('button',{name:'Kaydı incele / düzenle'}).click();
 assert.equal(await a.page.getByLabel('Proje / pilot adı *',{exact:true}).inputValue(),'CI efficiency draft');
 await a.page.getByLabel('Proje / pilot adı *',{exact:true}).fill('CI efficiency updated');
 await a.page.getByRole('button',{name:'Pilot kaydını güncelle'}).click();
 await a.page.getByRole('status').filter({hasText:'Pilot taslağı kaydedildi'}).waitFor();
 await visit(a.page,'/esnek-gorev-pilotu');
 await a.page.getByRole('button',{name:'Örnek doldur'}).click();
 await a.page.getByLabel('Görev adı *',{exact:true}).fill('CI flexible draft');
 await a.page.getByRole('button',{name:'Pilot görev taslağını kaydet'}).click();
 await a.page.getByRole('status').filter({hasText:'Pilot görev kaydı saklandı'}).waitFor();
 await visit(a.page,'/esnek-gorev-pilotu');
 await a.page.getByRole('button',{name:'İncele / düzenle'}).click();
 assert.equal(await a.page.getByLabel('Görev adı *',{exact:true}).inputValue(),'CI flexible draft');
 await visit(b.page,'/verimlilik-pilotu');
 await b.page.getByText('Kayıtlar yükleniyor…',{exact:true}).waitFor({state:'hidden'});
 await b.page.waitForFunction(()=>!document.body.textContent.includes('Kayıtlar yükleniyor'));
 assert.equal(await b.page.getByRole('button',{name:'Kaydı incele / düzenle'}).count(),0);
 await visit(m.page,'/verimlilik-pilotu');
 await m.page.waitForFunction(()=>location.hash==='#/');
 assert.equal(await m.page.getByRole('button',{name:'Pilot taslağı kaydet'}).count(),0);
 assert.equal(calls.filter(x=>x.id==='fixture-member'&&x.path==='/rpc/admin_private_pilot').length,0);
 await visit(m.page,'/belgeler');await emptyNotes(m.page);
 await m.page.getByRole('button',{name:'Belge notu ekle'}).click();
 await m.page.getByLabel('Belge adı',{exact:true}).fill('CI private note');
 await m.page.getByRole('button',{name:'Özel notu kaydet'}).click();
 await visible(m.page,'CI private note');
 await visit(m.page,'/belgeler');await visible(m.page,'CI private note');
 await visit(other.page,'/belgeler');await emptyNotes(other.page);
 assert.equal(await other.page.getByText('CI private note',{exact:true}).count(),0);
 await m.page.getByRole('button',{name:'Notu sil'}).click();
 assert.equal(await m.page.getByRole('button',{name:'Silmeyi onayla'}).isEnabled(),false);
 await m.page.getByLabel('Onay için SİL yazın').fill('SİL');
 await m.page.getByRole('button',{name:'Silmeyi onayla'}).click();
 await visible(m.page,'Silme makbuzu doğrulandı.');await emptyNotes(m.page);
 await visit(m.page,'/belgeler');await emptyNotes(m.page);
 for(const x of [a,b,m,other])assert.deepEqual(x.errors,[]);
 assert.ok(calls.some(x=>x.id==='fixture-admin'&&x.path==='/rpc/admin_private_pilot'&&x.body.p_action==='update'&&x.status===200));
 assert.ok(calls.some(x=>x.id==='fixture-admin-b'&&x.path==='/rpc/admin_private_pilot'&&x.body.p_action==='list'&&x.status===200));
 assert.ok(calls.some(x=>x.id==='fixture-member'&&x.path==='/rpc/delete_private_certificate_note'&&x.status===200));
 console.log('Pilot and certificate browser-to-PostgreSQL journeys passed with synthetic Auth only.');
}finally{await browser.close();}

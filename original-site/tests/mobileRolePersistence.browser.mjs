import assert from 'node:assert/strict';
import {chromium} from 'playwright';
const origin='http://127.0.0.1:4175',bridge='http://127.0.0.1:8769';
const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM_PATH||undefined});
const token=id=>'e30.'+Buffer.from(JSON.stringify({sub:id})).toString('base64url')+'.Zml4dHVyZQ';
const calls=[];
let visitSerial=0;
async function newPage(id){
 const page=await browser.newPage({viewport:{width:390,height:844},isMobile:true,serviceWorkers:'block'});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 let authModuleSeen=false;
 page.on('requestfailed',request=>{if(request.url().startsWith(origin))console.error('Fixture request failed',new URL(request.url()).pathname,request.failure()?.errorText);});
 await page.route('**/*',async route=>{
  const request=route.request(),u=new URL(request.url());
  if(u.origin!==origin)return route.abort();
  // Substitute only the authentication module, never the application adapter or SQL.
  if(u.pathname==='/src/lib/neonAuthClient.js'){
   authModuleSeen=true;
   const user={id,email:id+'@example.invalid',name:id,emailVerified:true};
   return route.fulfill({contentType:'application/javascript',body:
    'export const neonAuth={getSession:async()=>({data:{user:'+JSON.stringify(user)+'}}),getJWTToken:async()=>({data:{token:'+JSON.stringify(token(id))+'}}),signOut:async()=>({data:{success:true}})};export function authFailure(r){if(r?.error)throw Error("fixture");return r?.data??r;}'});
  }
  if(u.pathname.startsWith('/test-data/')){
   const path=u.pathname.slice('/test-data'.length);
   if(!path.startsWith('/rpc/')&&!(path==='/entity_records'&&request.method()==='GET'&&['eq.LaunchComplianceTask','eq.Company'].includes(u.searchParams.get('entity_type'))))return route.fulfill({status:403,json:{message:'Fixture endpoint disabled'}});
   const authorization=request.headers()['authorization']||'';
   assert.equal(authorization,'Bearer '+token(id));
   const response=await fetch(bridge+path+u.search,{method:request.method(),headers:{authorization,'content-type':'application/json'},body:request.postData()??undefined});
   const raw=await response.text();
   calls.push({id,path,status:response.status,body:request.postData()?request.postDataJSON():null,result:path==='/rpc/current_member_role'?JSON.parse(raw):undefined});
   return route.fulfill({status:response.status,contentType:'application/json',body:raw});
  }
  return route.continue();
 });
 return {page,errors,id,authSeen:()=>authModuleSeen};
}
async function visit(actor,path){
 const {page,id}=actor;
 const prior=calls.filter(x=>x.id===id&&x.path==='/rpc/current_member_role').length;
 // A new document is required even if revisiting the identical hash route.
 const roleResponse=page.waitForResponse(r=>new URL(r.url()).pathname==='/test-data/rpc/current_member_role'&&r.request().method()==='POST');
 await page.goto(origin+'/?fixture='+encodeURIComponent(path)+'&visit='+String(++visitSerial)+'#'+path);
 assert.equal((await roleResponse).status(),200,'Fresh role response failed');
 try{await page.getByRole('button',{name:'Menüyü aç'}).waitFor({timeout:20000});}catch(error){console.error('Fixture route',path,'actual',new URL(page.url()).hash,'auth intercepted',actor.authSeen(),'page errors',actor.errors);throw error;}
 assert.equal(actor.authSeen(),true,'Synthetic auth module was not intercepted');
 const role=calls.filter(x=>x.id===id&&x.path==='/rpc/current_member_role');
 assert.ok(role.length>prior,'No fresh role RPC for '+id+' / '+path);
 assert.equal(role.at(-1).status,200,'Role RPC rejected');
 const expected=id.startsWith('fixture-admin')?'admin':'member';
 assert.equal(role.at(-1).result?.role,expected,'Wrong fixture role');
 const adminPaths=['/verimlilik-pilotu','/esnek-gorev-pilotu','/proje-merkezi','/lansman-hazirlik'];
 const target=expected==='member'&&adminPaths.includes(path)?'/':path;
 await page.waitForFunction(expectedHash=>location.hash===expectedHash,'#'+target);
 assert.equal(new URL(page.url()).hash,'#'+target,'Wrong route after role check');
}
async function submitValid(page,buttonName,notice,expectedPath){
 const button=page.getByRole('button',{name:buttonName,exact:true});
 const invalid=await button.evaluate(el=>Array.from(el.form.elements).filter(x=>x.willValidate&&!x.validity.valid).map(x=>({label:x.labels?.[0]?.textContent?.trim().slice(0,100),reason:x.validationMessage,stepMismatch:x.validity.stepMismatch})));
 assert.deepEqual(invalid,[],'Native form validation prevented '+buttonName);
 const responsePromise=page.waitForResponse(r=>new URL(r.url()).pathname===expectedPath&&r.request().method()==='POST'&&['create','update'].includes(r.request().postDataJSON()?.p_action));
 await button.click();
 const result=await responsePromise;
 assert.equal(result.status(),200,'Mutation rejected for '+buttonName);
 await page.getByRole('status').filter({hasText:notice}).waitFor();
}
async function opportunityMutation(page,action,perform){
 const url='/test-data/rpc/admin_private_opportunity';
 const prior=calls.filter(x=>x.path==='/rpc/admin_private_opportunity'&&x.id==='fixture-admin'&&x.body?.p_action==='list').length;
 const [receipt]=await Promise.all([
  page.waitForResponse(r=>new URL(r.url()).pathname===url&&r.request().method()==='POST'&&r.request().postDataJSON()?.p_action===action),
  Promise.resolve().then(perform)
 ]);
 assert.equal(receipt.status(),200,'Opportunity '+action+' rejected');
 const result=await receipt.json();
 assert.equal(result.ok,true);
 await page.waitForFunction(()=>!document.body.textContent.includes('Yükleniyor...')&&!!document.querySelector('[data-testid="current-opportunity-stage"]')&&Array.from(document.querySelectorAll('select[aria-label="Kaynak doğrulaması"]')).some(x=>!x.disabled));
 const lists=calls.filter(x=>x.path==='/rpc/admin_private_opportunity'&&x.id==='fixture-admin'&&x.body?.p_action==='list');
 assert.ok(lists.length>prior,'Opportunity refresh missing after '+action);
 assert.equal(lists.at(-1).status,200,'Opportunity refresh failed');
 return result;
}
async function directOpportunity(id,data,status){
 const response=await fetch(bridge+'/rpc/admin_private_opportunity',{method:'POST',headers:{authorization:'Bearer '+token(id),'content-type':'application/json'},body:JSON.stringify(data)});
 assert.equal(response.status,status,'Direct opportunity authorization or stage guard');
 return response.json();
}
async function visible(page,text){await page.getByText(text,{exact:true}).waitFor();}
async function emptyNotes(page){await visible(page,'Özel belge notu yok');}
try{
 const a=await newPage('fixture-admin'),b=await newPage('fixture-admin-b'),m=await newPage('fixture-member'),other=await newPage('fixture-member-b');
 await visit(a,'/verimlilik-pilotu');
 await a.page.getByRole('button',{name:'Örnek yükle'}).click();
 await a.page.getByLabel('Proje / pilot adı *',{exact:true}).fill('CI efficiency draft');
 const worker=a.page.getByRole('spinbutton',{name:/Çalışan sayısı/});
 assert.equal(await worker.inputValue(),'10');
 assert.equal(await worker.evaluate(x=>x.validity.valid),true,'Example integer worker count must pass native validity');
 await worker.fill('10.5');
 assert.equal(await worker.evaluate(x=>x.validity.stepMismatch),true,'Fractional worker count must fail native validity');
 await worker.fill('10');
 await submitValid(a.page,'Pilot taslağı kaydet','Pilot taslağı kaydedildi','/test-data/rpc/admin_private_pilot');
 await visit(a,'/verimlilik-pilotu');
 await a.page.getByRole('button',{name:'Kaydı incele / düzenle'}).waitFor();
 await a.page.getByRole('button',{name:'Kaydı incele / düzenle'}).click();
 assert.equal(await a.page.getByLabel('Proje / pilot adı *',{exact:true}).inputValue(),'CI efficiency draft');
 await a.page.getByLabel('Proje / pilot adı *',{exact:true}).fill('CI efficiency updated');
 await submitValid(a.page,'Pilot kaydını güncelle','Pilot taslağı kaydedildi','/test-data/rpc/admin_private_pilot');
 await visit(a,'/esnek-gorev-pilotu');
 await a.page.getByRole('button',{name:'Örnek doldur'}).click();
 await a.page.getByLabel('Görev adı *',{exact:true}).fill('CI flexible draft');
 await submitValid(a.page,'Pilot görev taslağını kaydet','Pilot görev kaydı saklandı','/test-data/rpc/admin_private_pilot');
 await visit(a,'/esnek-gorev-pilotu');
 await a.page.getByRole('button',{name:'İncele / düzenle'}).click();
 assert.equal(await a.page.getByLabel('Görev adı *',{exact:true}).inputValue(),'CI flexible draft');
 await a.page.getByLabel('Görev adı *',{exact:true}).fill('CI flexible updated');
 await submitValid(a.page,'Taslağı güncelle','Pilot görev kaydı saklandı','/test-data/rpc/admin_private_pilot');
 await visit(a,'/esnek-gorev-pilotu');
 await visible(a.page,'CI flexible updated');
 await visit(b,'/esnek-gorev-pilotu');
 await b.page.getByText('Henüz görev taslağı yok.',{exact:false}).waitFor();
 assert.equal(await b.page.getByText('CI flexible updated',{exact:true}).count(),0);
 await visit(b,'/verimlilik-pilotu');
 await b.page.getByText('Henüz kayıtlı senaryo yok.',{exact:false}).waitFor();
 assert.ok(calls.some(x=>x.id==='fixture-admin-b'&&x.path==='/rpc/admin_private_pilot'&&x.body.p_action==='list'&&x.status===200));
 assert.equal(await b.page.getByRole('button',{name:'Kaydı incele / düzenle'}).count(),0);
 await visit(a,'/proje-merkezi');
 await a.page.getByText('Yükleniyor...',{exact:true}).waitFor({state:'hidden'});
 await a.page.getByRole('button',{name:'Fırsat ekle'}).click();
 await a.page.getByLabel('Proje/ilan başlığı *',{exact:true}).fill('CI private opportunity');
 await a.page.getByLabel('İlan kaynağı *',{exact:true}).fill('CI synthetic source');
 await a.page.getByLabel('İlanın HTTPS bağlantısı *',{exact:true}).fill('https://example.invalid/ci-opportunity');
 const created=await opportunityMutation(a.page,'create',()=>a.page.getByRole('button',{name:'Yalnız iç araştırma kaydı oluştur'}).click());
 await visible(a.page,'0/11 tamamlandı');
 await a.page.getByRole('button',{name:'Sonraki aşama'}).click();
 await a.page.getByRole('alert').filter({hasText:'Önce ilan kaynağını doğrulayın.'}).waitFor();
 await directOpportunity(a.id,{p_action:'advance',p_id:created.id,p_revision:created.revision,p_data:{}},409);
 await directOpportunity(b.id,{p_action:'update',p_id:created.id,p_revision:created.revision,p_data:{verification_status:'source_checked'}},403);
 await directOpportunity(m.id,{p_action:'list'},403);
 await opportunityMutation(a.page,'update',()=>a.page.getByRole('combobox',{name:'Kaynak doğrulaması',exact:true}).selectOption('source_checked'));
 await a.page.getByRole('button',{name:'Sonraki aşama'}).click();
 await a.page.getByRole('alert').filter({hasText:'Mevcut aşamada tamamlanmamış 1 kontrol maddesi var.'}).waitFor();
 await directOpportunity(a.id,{p_action:'update',p_id:created.id,p_revision:created.revision,p_data:{bid_decision:'pursue'}},409);
 const groups=[
  ['Fırsat keşfi',['İlanın asıl kaynağını ve referansını doğrula'],'Ön yeterlik'],
  ['Ön yeterlik',['Yeterlik, teknik şartname ve teminatı incele','Alt yüklenici ve İŞKUR/İSG mevzuatını değerlendir'],'Çözüm ve ortaklar'],
  ['Çözüm ve ortaklar',['Benzer imalat/üretici araştırması yap','Malzeme, tedarik ve lojistik paketlerini karşılaştır'],'Teklif / fizibilite'],
  ['Teklif / fizibilite',['Teknik ve mali fizibiliteyle teklif kararı ver'],'Sözleşme'],
  ['Sözleşme',['Ticari temsil, sözleşme ve sigorta kontrolü'],'Mobilizasyon'],
  ['Mobilizasyon',['İSG, kalite ve saha başlangıcını denetle'],'Uygulama'],
  ['Uygulama',['Kalite, maliyet ve iş programını izle'],'Teslim ve kabul'],
  ['Teslim ve kabul',['Teslim tutanağını ve kabulü doğrula'],'Kapanış'],
  ['Kapanış',['Hakediş, garanti ve tahsilat kapanışı'],null]
 ];
 await opportunityMutation(a.page,'update',()=>a.page.getByRole('combobox',{name:'İhale/teklif kararı',exact:true}).selectOption('pursue'));
 const gateLabels=['İhale/ticari yeterlik','Şirket/temsil yetkisi','Karşı taraf doğrulaması','Yazılı sözleşme','Hukuki inceleme','İSG/kalite planı','Teslim ve kabul belgesi'];
 for(const label of gateLabels){
  const checkbox=a.page.getByRole('checkbox',{name:label,exact:true});
  assert.equal(await checkbox.isChecked(),false,'Gate must start unchecked: '+label);
  // Controlled React checkbox reflects persisted state, not an optimistic local toggle.
  await opportunityMutation(a.page,'update',async()=>{
   await checkbox.evaluate(el=>el.scrollIntoView({block:'center',inline:'nearest'}));
   await checkbox.click();
  });
  assert.equal(await checkbox.isChecked(),true,'Persisted gate is not checked: '+label);
 }
 let completed=0;
 for(const [stage,tasks,next] of groups){
  await a.page.getByTestId('current-opportunity-stage').filter({hasText:stage}).waitFor();
  for(const name of tasks){
   await opportunityMutation(a.page,'task',()=>a.page.getByRole('combobox',{name,exact:true}).selectOption('done'));
   await visible(a.page,String(++completed)+'/11 tamamlandı');
  }
  if(next)await opportunityMutation(a.page,'advance',()=>a.page.getByRole('button',{name:'Sonraki aşama'}).click());
 }
 assert.equal(completed,11);
 assert.equal(await a.page.getByRole('button',{name:'Sonraki aşama'}).isDisabled(),true);
 await visit(a,'/proje-merkezi');
 await visible(a.page,'11/11 tamamlandı');
 await a.page.getByTestId('current-opportunity-stage').filter({hasText:'Kapanış'}).waitFor();
 for(const label of gateLabels)assert.equal(await a.page.getByRole('checkbox',{name:label,exact:true}).isChecked(),true,'Gate lost after reload: '+label);
 await visit(b,'/proje-merkezi');
 await b.page.getByText('Yükleniyor...',{exact:true}).waitFor({state:'hidden'});
 await visible(b.page,'Fırsat kaydı seçin');
 assert.equal(await b.page.getByText('CI private opportunity',{exact:true}).count(),0);
 await visit(m,'/proje-merkezi');
 assert.equal(await m.page.getByRole('button',{name:'Fırsat ekle'}).count(),0);
 await visit(m,'/verimlilik-pilotu');
 await m.page.waitForFunction(()=>location.hash==='#/');
 await m.page.getByRole('alert').filter({hasText:'Panel verileri alınamadı'}).waitFor();
 assert.equal(await m.page.getByRole('button',{name:'Pilot taslağı kaydet'}).count(),0);
 assert.equal(calls.filter(x=>x.id==='fixture-member'&&x.path==='/rpc/admin_private_pilot').length,0);
 await visit(m,'/belgeler');await emptyNotes(m.page);
 await m.page.getByRole('button',{name:'Belge notu ekle'}).click();
 await m.page.getByLabel('Belge adı',{exact:true}).fill('CI private note');
 await m.page.getByRole('button',{name:'Özel notu kaydet'}).click();
 await visible(m.page,'CI private note');
 await visit(m,'/belgeler');await visible(m.page,'CI private note');
 await visit(other,'/belgeler');await emptyNotes(other.page);
 assert.equal(await other.page.getByText('CI private note',{exact:true}).count(),0);
 await m.page.getByRole('button',{name:'Notu sil'}).click();
 assert.equal(await m.page.getByRole('button',{name:'Silmeyi onayla'}).isEnabled(),false);
 await m.page.getByLabel('Onay için SİL yazın').fill('SİL');
 await m.page.getByRole('button',{name:'Silmeyi onayla'}).click();
 await visible(m.page,'Silme makbuzu doğrulandı.');await emptyNotes(m.page);
 await visit(m,'/belgeler');await emptyNotes(m.page);

 // Legal review: real read and mutation, no optimistic success or evidence approval.
 await visit(a,'/lansman-hazirlik');
 const legal=a.page.getByRole('article').filter({has:a.page.getByRole('heading',{name:'CI legal review',exact:true})});
 const stage=legal.getByRole('combobox',{name:'İnceleme aşaması: CI legal review'});
 await stage.waitFor();
 assert.equal(await stage.inputValue(),'todo');
 assert.deepEqual(await stage.locator('option').evaluateAll(xs=>xs.map(x=>x.value)),['todo','in_review','in_progress']);
 assert.equal(await a.page.getByRole('article').filter({hasText:'CI terminal review'}).getByRole('combobox').count(),0);
 assert.equal(await a.page.getByText('CI demo review',{exact:true}).count(),0);
 assert.equal(await a.page.getByText('CI legacy review',{exact:true}).count(),0);
 await stage.selectOption('in_review');
 const confirm=legal.getByRole('checkbox');
 const save=legal.getByRole('button',{name:'İnceleme aşamasını kaydet',exact:true});
 assert.equal(await confirm.isChecked(),false);
 assert.equal(await confirm.evaluate(el=>el.validity.valueMissing),true);
 await confirm.evaluate(el=>el.scrollIntoView({block:'center'}));
 await confirm.check();
 await save.evaluate(el=>el.scrollIntoView({block:'center'}));
 const [receiptResponse]=await Promise.all([
  a.page.waitForResponse(r=>new URL(r.url()).pathname==='/test-data/rpc/admin_set_legal_review_stage'&&r.request().method()==='POST'),
  save.click()
 ]);
 assert.equal(receiptResponse.status(),200);
 const legalReceipt=await receiptResponse.json();
 assert.equal(legalReceipt.id,'77910000-0000-4000-8000-000000000001');
 assert.equal(legalReceipt.stage,'in_review');
 assert.equal(legalReceipt.changed,true);
 await a.page.getByRole('status').filter({hasText:'İnceleme aşaması kaydedildi ve yeniden okundu.'}).waitFor();
 assert.equal(await stage.inputValue(),'in_review');
 await legal.getByText('Ücretli operasyon ön koşulu',{exact:true}).waitFor();
 await visit(a,'/lansman-hazirlik');
 await stage.waitFor();
 assert.equal(await stage.inputValue(),'in_review');
 await visit(b,'/lansman-hazirlik');
 await visible(b.page,'CI other legal review');
 assert.equal(await b.page.getByText('CI legal review',{exact:true}).count(),0);
 for(const actor of [m,other]){
  await visit(actor,'/lansman-hazirlik');
  assert.equal(await actor.page.getByRole('button',{name:'İnceleme aşamasını kaydet'}).count(),0);
 }
 const legalBody={p_id:legalReceipt.id,p_expected_updated_at:legalReceipt.updated_at,p_stage:'in_progress',p_confirm:true};
 async function directLegal(actor,body,expected){
  const res=await fetch(bridge+'/rpc/admin_set_legal_review_stage',{method:'POST',headers:{authorization:'Bearer '+token(actor),'content-type':'application/json'},body:JSON.stringify(body)});
  assert.equal(res.status,expected,'Legal server authorization or stage guard: '+actor);
 }
 await directLegal('fixture-admin-b',legalBody,403);
 await directLegal('fixture-member',legalBody,403);
 await directLegal('fixture-member-b',legalBody,403);
 await directLegal('fixture-admin',{...legalBody,p_stage:'done'},400);
 await directLegal('fixture-admin',{...legalBody,p_expected_updated_at:'2026-01-01T00:00:00+00:00'},409);
 assert.ok(calls.some(x=>x.id==='fixture-admin'&&x.path==='/entity_records'&&x.status===200));
 assert.equal(calls.filter(x=>x.path==='/rpc/admin_set_legal_review_stage'&&x.status===200).length,1);
 // Publication is shared by verified administrators; private source fields stay server-side.
 async function moderate(actor, state) {
  await visit(actor,'/ihale-yayinlari');
  await actor.page.getByRole('button',{name:new RegExp('CI .*publication.*'+state)}).waitFor();
  assert.equal(await actor.page.getByText('fixture-hidden').count(),0);
 }
 async function changePublication(actor,name,expected){
  const [response]=await Promise.all([
   actor.page.waitForResponse(r=>new URL(r.url()).pathname==='/test-data/rpc/admin_set_tender_publication'),
   actor.page.getByRole('button',{name,exact:true}).click()
  ]);
  assert.equal(response.status(),expected);
  if(expected===200)await actor.page.locator('p[role=status]').waitFor();
  else await actor.page.getByText(/Kayıt güncellenemedi/).waitFor();
 }
 await moderate(a,'Araştırma');
 await moderate(b,'Araştırma');
 const due=a.page.locator('input[type=date]');
 const originalDay=await due.inputValue();
 await due.fill('2001-01-01');
 const publish='Kaynak doğrulandı — yayımla';
 assert.equal(await a.page.getByRole('button',{name:publish,exact:true}).isDisabled(),true);
 await due.fill(originalDay);
 await a.page.getByLabel('İlan başlığı').fill('CI reviewed publication');
 await changePublication(a,publish,200);
 await changePublication(b,'Taslağı kaydet (yayını kaldır)',409);
 await moderate(b,'Yayında');
 await changePublication(b,'Yayından kaldır',200);
 await moderate(a,'Araştırma');
 assert.equal(await a.page.getByLabel('İlan başlığı').inputValue(),'CI reviewed publication');
 const publishedCall=calls.find(x=>x.path==='/rpc/admin_set_tender_publication'&&x.body.p_action==='publish');
 assert.equal(publishedCall.status,200);
 for(const rpc of ['admin_tender_publication_list','admin_set_tender_publication']){
  const response=await fetch(bridge+'/rpc/'+rpc,{method:'POST',headers:{authorization:'Bearer '+token('fixture-member'),'content-type':'application/json'},
   body:JSON.stringify(rpc.endsWith('_list')?{}:publishedCall.body)});
  assert.equal(response.status,403);
 }
 // Synthetic bytes only, owner and admin use the real application panels.
 async function companyRpc(actor,rpc,body,status=200){
  const response=await fetch(bridge+'/rpc/'+rpc,{method:'POST',headers:{authorization:'Bearer '+token(actor),'content-type':'application/json'},body:JSON.stringify(body)});
  assert.equal(response.status,status,rpc+' '+actor);
  return response.json();
 }
 const ownerId='fixture-member', outsiderId='fixture-member-b';
 const companyArgs={p_company_id:'77890000-0000-4000-8000-000000000001'};
 const sample={...companyArgs,p_document_type:'vergi_levhasi',p_content_base64:Buffer.from('%PDF-CI-synthetic').toString('base64')};
 await companyRpc(outsiderId,'quarantine_company_document',sample,403);
 await visit(m,'/firma-kayit');
 await m.page.getByRole('button',{name:'Kayıtlı firma belgeleri'}).click();
 await m.page.locator('input[type=file]').setInputFiles({
  name:'fixture.pdf',mimeType:'application/pdf',buffer:Buffer.from(sample.p_content_base64,'base64')
 });
 const uploadButton=m.page.getByRole('button',{name:'Karantinaya gönder',exact:true});
 assert.equal(await uploadButton.isDisabled(),true);
 await m.page.getByRole('checkbox',{name:/Bu şirket belgesini özel/}).check();
 const [uploaded]=await Promise.all([
  m.page.waitForResponse(r=>new URL(r.url()).pathname==='/test-data/rpc/quarantine_company_document'),
  uploadButton.click()
 ]);
 assert.equal(uploaded.status(),200);
 const upload=await uploaded.json();
 await visible(m.page,'Karantinada · PDF · 1 KiB');
 await visible(m.page,'Tarama bekleniyor.');
 assert.equal(upload.changed,true);
 assert.equal((await companyRpc(ownerId,'quarantine_company_document',sample)).changed,false);
 const owned=await companyRpc(ownerId,'my_company_document_quarantine',companyArgs);
 assert.deepEqual(owned.items.map(row=>row.upload_id),[upload.upload_id]);
 await companyRpc(outsiderId,'my_company_document_quarantine',companyArgs,403);
 await companyRpc(ownerId,'admin_company_document_quarantine',{p_limit:50},403);
 const adminList=await companyRpc('fixture-admin','admin_company_document_quarantine',{p_limit:50});
 assert.equal(adminList.items.length,1);
 assert.deepEqual(Object.keys(adminList.items[0]).sort(),['company_id','company_name','format','scan_state','size_bytes','state','type','upload_id','uploaded_at']);
 await visit(a,'/firma-dogrulama');
 await visible(a.page,'CI synthetic company');
 const correctionCompany={p_company_id:'77890000-0000-4000-8000-000000000002'};
 const correction={...correctionCompany,p_id:'77890000-0000-4000-8000-000000000003',p_confirm:true};
 const sendBackButton=a.page.getByRole('button',{name:'Düzeltme için iade et'});
 await sendBackButton.waitFor();
 assert.equal(await sendBackButton.isDisabled(),true);
 await companyRpc(ownerId,'return_incomplete_verification',correction,403);
 await companyRpc('fixture-admin','return_incomplete_verification',{...correction,p_confirm:false},400);
 await a.page.getByRole('checkbox',{name:/Eksik belgeleri kontrol ettim/}).check();
 await sendBackButton.click();
 await visible(a.page,'Başvuru eksik belgelerin tamamlanması için firmaya iade edildi.');
 await visible(a.page,'Bekleyen başvuru yok');
 await companyRpc('fixture-admin-b','return_incomplete_verification',correction,409);
 await companyRpc(ownerId,'my_company_verification_status',correctionCompany,403);
 const correctionState=await companyRpc(outsiderId,'my_company_verification_status',correctionCompany);
 assert.equal(correctionState.intake_status,'no_open_intake');
 assert.deepEqual(correctionState.correction_documents.sort(),['imza_sirkuleri','ticaret_sicil','vergi_levhasi']);
 assert.equal(JSON.stringify(correctionState).includes('fixture-admin'),false);
 for(const actor of [other,m]){
  await visit(actor,'/firma-kayit');
  await actor.page.getByRole('button',{name:'Kayıtlı başvuruyu görüntüle'}).click();
  if(actor===other){
   await actor.page.getByText(/Son başvurunuz iade edildi/).waitFor();
   await visible(actor.page,'CI correction');
  }else{
   await visible(actor.page,'Sunucuda açık başvuru kaydı yok.');
   assert.equal(await actor.page.getByText(/Son başvurunuz iade edildi/).count(),0);
   await visible(actor.page,'CI synthetic company');
  }
 }
 await visible(a.page,'Vergi levhası · PDF · 1 KiB');
 await visible(a.page,'Tarama bekleniyor.');
 const withdrawal={...companyArgs,p_upload_id:upload.upload_id};
 await companyRpc(outsiderId,'withdraw_company_document_quarantine',withdrawal,403);
 await companyRpc('fixture-admin','withdraw_company_document_quarantine',withdrawal,403);
 await m.page.getByRole('button',{name:'Kayıtlı firma belgeleri'}).waitFor({state:'hidden'});
 await m.page.getByRole('button',{name:'3. Belgeler',exact:true}).click();
 await visible(m.page,'Karantinada · PDF · 1 KiB');
 await visible(m.page,'Tarama bekleniyor.');
 await m.page.getByRole('button',{name:'Geri çek',exact:true}).click();
 await m.page.getByRole('button',{name:'Geri çekmeyi onayla'}).click();
 await visible(m.page,'Karantina kaydının geri çekildiği sunucu tarafından doğrulandı.');
 assert.equal((await companyRpc(ownerId,'withdraw_company_document_quarantine',withdrawal)).changed,false);
 await a.page.getByRole('button',{name:'Karantinayı yenile'}).click();
 await visible(a.page,'Bekleyen uygun karantina kaydı yok.');
 assert.equal(await a.page.getByText('CI synthetic company').count(),0);
 assert.ok(calls.some(x=>x.path==='/rpc/admin_company_verification_queue'&&x.status===200));
 console.log('Tender publication and document quarantine journeys passed with synthetic accounts.');
 for(const x of [a,b,m,other])assert.deepEqual(x.errors,[]);
 for(const kind of ['EfficiencyPilot','FlexibleWorkPilot']){
  assert.ok(calls.some(x=>x.id==='fixture-admin'&&x.path==='/rpc/admin_private_pilot'&&x.body.p_kind===kind&&x.body.p_action==='update'&&x.status===200),'Missing update evidence for '+kind);
 }
 assert.ok(calls.some(x=>x.id==='fixture-admin-b'&&x.path==='/rpc/admin_private_pilot'&&x.body.p_action==='list'&&x.status===200));
 assert.ok(calls.some(x=>x.id==='fixture-member'&&x.path==='/rpc/delete_private_certificate_note'&&x.status===200));
 console.log('Pilot, certificate, legal review and nine-stage opportunity browser-to-PostgreSQL journeys passed with synthetic Auth only.');
}catch(error){
 console.error('Fixture RPC summary:',JSON.stringify(calls.map(x=>({id:x.id,path:x.path,status:x.status,action:x.body?.p_action,role:x.result?.role}))));
 throw error;
}finally{await browser.close();}

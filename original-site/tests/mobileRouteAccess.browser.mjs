import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { routeInventory as i } from './routeInventory.mjs';
const origin='http://127.0.0.1:4175';
const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM_PATH||undefined});
try{
 const page=await browser.newPage({viewport:{width:390,height:844},isMobile:true});
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.route('**/*',async route=>{
  const u=new URL(route.request().url());
  if(u.origin!==origin)return route.abort();
  if(u.pathname==='/test-auth/get-session')return route.fulfill({json:null});
  if(u.pathname.startsWith('/test-auth/'))return route.abort();
  return route.continue();
 });
 // Use a fresh navigation per route, not a stale React root after hash navigation.
 async function visit(path){
  await page.goto(origin+'/?route-fixture='+encodeURIComponent(path)+'#'+path,{waitUntil:'domcontentloaded'});
  await page.waitForFunction(()=>document.querySelector('#root')?.textContent?.trim().length>20,{timeout:20000});
 }
 for(const route of i.private){
  if(route==='/')continue;
  const path=route.replace(':id','00000000-0000-4000-8000-000000000001');
  await visit(path);
  await page.waitForFunction(()=>location.hash.startsWith('#/login'),{timeout:20000});
  await page.getByRole('button',{name:'Giriş yap',exact:true}).waitFor({timeout:20000});
  assert.equal(errors.length,0,'Unexpected JS errors in '+route+': '+errors.join(';'));
 }
 await visit('/');
 await page.waitForFunction(()=>location.hash.startsWith('#/ilk-hizmet'),{timeout:20000});
 for(const route of [...i.public,...i.auth]){
  await visit(route);
  // Reset-password without a token may legitimately redirect to recovery/login.
  if(route!=='/reset-password')assert.equal(new URL(page.url()).hash.split('?')[0],'#'+route,'Unexpected redirect '+route);
  assert.equal(errors.length,0,'Unexpected JS errors in '+route+': '+errors.join(';'));
 }
 console.log('Mobile anonymous route coverage: 41 configured routes, no live auth or production writes.');
}finally{await browser.close();}

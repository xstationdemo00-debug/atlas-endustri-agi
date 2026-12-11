import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,readdirSync} from 'node:fs';
import {routeInventory as i} from './routeInventory.mjs';
const app=readFileSync(new URL('../src/App.jsx',import.meta.url),'utf8');
const nav=readFileSync(new URL('../src/lib/nav.js',import.meta.url),'utf8');
test('all configured routes are inventoried and menu links resolve',()=>{
 const protectedRoutes=[...app.matchAll(/<Route path="([^"]+)" element={<([A-Za-z]+) \/>} \/>/g)].map(x=>x[1]).filter(x=>x!=='*');
 const publicRoutes=['/hizmetler',...Array.from(app.matchAll(/^\s*'(\/[^']+)': [A-Za-z]+,/gm),x=>x[1])];
 const authRoutes=Array.from(app.matchAll(/if \(matchPath\('([^']+)', location\.pathname\)\)/g),x=>x[1]);
 assert.deepEqual(protectedRoutes,i.private);assert.deepEqual(publicRoutes,i.public);assert.deepEqual(authRoutes,i.auth);
 const all=[...i.public,...i.auth,...i.private];assert.equal(all.length,41);assert.equal(new Set(all).size,41);
 for(const x of nav.matchAll(/to: '([^']+)'/g))assert.ok(all.includes(x[1]),'Missing menu route '+x[1]);
 const admin=nav.match(/export const ADMIN_ONLY_PATHS = \[([\s\S]*?)\];/)[1];
 assert.deepEqual(Array.from(admin.matchAll(/'([^']+)'/g),x=>x[1]),i.admin);
 for(const route of i.admin)assert.ok(i.private.includes(route));
 const pages=readdirSync(new URL('../src/pages/',import.meta.url)).filter(x=>x.endsWith('.jsx')).map(x=>x.slice(0,-4));
 for(const name of i.disabled){assert.ok(pages.includes(name));assert.ok(!app.includes('@/pages/'+name));}
});

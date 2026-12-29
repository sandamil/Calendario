// Sin acceso a Internet ni al almacenamiento del navegador.
import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
const events = {};
const scope = 'https://example.invalid/Calendario/';
const current = {url:scope,id:'1',postMessage: m => messages.push(m)};
const messages = [];
let windows = [current,{url:scope,id:'2'}];
let installed, switches = 0, downloads = 0;
const saved = new Map();
const cache = {
  addAll: async items => {installed = items.map(r => r.url);},
  put: async (url,response) => saved.set(url,response)
};
const env = {
  URL, Request,
  caches:{open:async()=>cache,match:async url=>saved.get(url)},
  fetch:async()=>{downloads++;return new Response('tutorial');},
  self:{
    addEventListener:(name,fn)=>events[name]=fn,
    registration:{scope},clients:{matchAll:async()=>windows},
    skipWaiting:async()=>switches++
  }
};
vm.runInNewContext(fs.readFileSync('build/web/offline.js','utf8'),env);
let pending;
const waitUntil = p => {pending=p;};
events.install({waitUntil});
await pending;
assert.ok(installed.includes(scope+'sqlite3.wasm'));
assert.ok(installed.includes(scope+'main.dart.js'));
assert.ok(!installed.some(url=>url.endsWith('.gif')));
const request = new Request(scope+'assets/assets/other/turnos.gif');
for(let i=0;i<2;i++){
  events.fetch({request,respondWith:waitUntil});
  await pending;
}
assert.equal(downloads,1);
events.fetch({request:new Request('https://example.invalid/auth'),respondWith:()=>assert.fail()});
const msg={data:'apply-calendar-update',source:current,waitUntil};
events.message(msg);
await pending;
assert.equal(switches,0);
assert.deepEqual(messages,['calendar-other-tabs']);
windows=[current];
events.message(msg);
await pending;
assert.equal(switches,1);
const bytes=installed.reduce((n,url)=>n+fs.statSync('build/web/'+decodeURIComponent(url.slice(scope.length))).size,0);
console.log('OK',installed.length,'recursos esenciales,',bytes,'bytes. Tutorial bajo demanda y actualización con una sola ventana.');
const notifications=[];
env.self.registration.showNotification=async (_,options)=>notifications.push(options);
events.push({data:{json:()=>({id:'demo',body:'privado'})},waitUntil});
await pending;
events.push({data:{json:()=>({id:'../'})},waitUntil});
assert.equal(notifications.length,1);
assert.equal(notifications[0].tag,'calendario-demo');
assert.ok(!notifications[0].body.includes('privado'));
let opened;
windows=[];
env.self.clients.openWindow=async url=>opened=url;
events.notificationclick({notification:{close(){}},waitUntil});
await pending;
assert.equal(opened,scope);

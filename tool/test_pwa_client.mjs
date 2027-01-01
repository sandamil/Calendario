import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';

let updates=0, now=0, calls=[], unsubscribed=0, permission='denied', online=true;
const events={};
const sub={unsubscribe:async()=>{unsubscribed++;reg.pushManager.getSubscription=async()=>null;}};
const reg={
  active:true,
  update:async()=>{updates++;},
  addEventListener(){},
  pushManager:{
    getSubscription:async()=>null,
    subscribe:async()=>{reg.pushManager.getSubscription=async()=>sub;return sub;}
  }
};
const window={PushManager:{},Notification:{requestPermission:async()=>permission},
  addEventListener:(name,cb)=>events[name]=cb};
const env={
  navigator:{onLine:true,serviceWorker:{
    register:async()=>reg,getRegistration:async()=>reg,addEventListener(){}
  }},
  document:{visibilityState:'visible',baseURI:'https://example.invalid/',addEventListener:(name,cb)=>events[name]=cb},
  window,Notification:window.Notification,URL,location:{href:'https://example.invalid/'},
  AbortSignal,Date:{now:()=>now},fetch:async(url,{method})=>{calls.push(method);return {ok:online};}
};
const src=fs.readFileSync('web/flutter_bootstrap.js','utf8');
vm.runInNewContext(src.slice(src.indexOf("if ('serviceWorker'")),env);
await new Promise(resolve=>setImmediate(resolve));
events.visibilitychange();
assert.equal(updates,0);
now=900001;
env.navigator.onLine=false;
events.visibilitychange();
assert.equal(updates,0);
env.navigator.onLine=true;
events.online();
events.visibilitychange();
assert.equal(updates,1);
const push=action=>window.calendarPush(action,'https://example.invalid/devices','demo');
assert.equal(await push('enable'),'denied');
assert.equal(calls.length,0);
permission='granted';
assert.equal(await push('enable'),'on');
assert.equal(await push('status'),'on');
assert.equal(await push('disable'),'off');
assert.equal(unsubscribed,1);
online=false;
assert.equal(await push('enable'),'error');
assert.equal(unsubscribed,2);
assert.deepEqual(calls,['POST','DELETE','POST']);
console.log('OK actualización al volver, intervalo, permiso, alta y baja y fallo de red.');

let banner;
const buttons = {};
env.navigator.serviceWorker.controller = {};
Object.assign(env.document,{
  getElementById:()=>banner,
  body:{append:node=>{banner=node;}},
  createElement:()=>({style:{},setAttribute(){},remove(){banner=null;},
    append(node){if(node.onclick)buttons[node.textContent]=node.onclick;}}),
});
reg.waiting={};
events.pageshow();
assert.ok(banner);
env.calendarEditDepth=1;
buttons['Actualizar']();
assert.ok(banner);
env.calendarEditDepth=0;
console.log('OK edición protegida durante actualización');
buttons['Más tarde']();
events.visibilitychange();
assert.equal(banner,null);
reg.waiting={};
events.pageshow();
assert.ok(banner);
console.log('OK aplazamiento por actualización y detección de una versión posterior.');
const sent=[];
sub.toJSON=()=>({endpoint:'https://web.push.apple.com/example'});
env.fetch=async (url,options)=>{
  assert.equal(options.headers.Authorization,'Bearer mock');
  const body=JSON.parse(options.body);
  sent.push(body.action);
  assert.equal(body.subscription.endpoint,sub.toJSON().endpoint);
  return {ok:true,json:async()=>true};
};
const authenticated=op=>window.calendarPush(op,'https://example.invalid/rpc','key','mock','api');
assert.equal(await authenticated('enable'),'on');
assert.equal(await authenticated('status'),'on');
assert.equal(await window.calendarSchedule('https://example.invalid/rpc',[123],'mock','api'),true);
assert.equal(await authenticated('disable'),'off');
assert.deepEqual(sent,['enable','status','schedule','disable']);
console.log('OK suscripción autenticada y programación');

let googleRequests=0;
window.google={accounts:{oauth2:{initTokenClient:options=>({
  requestAccessToken(){
    googleRequests++;
    assert.equal(options.include_granted_scopes,false);
    assert.equal(options.client_id,'demo-client');
    if(options.scope.endsWith('.readonly'))options.callback({access_token:'test-token'});
    else options.callback({error:'access_denied'});
  }
})}}};
assert.equal(await window.calendarGoogleReady(),true);
assert.equal(googleRequests,0);
assert.equal(await window.calendarGoogleAccess('demo-client','calendar.events.readonly'),'test-token');
await assert.rejects(window.calendarGoogleAccess('demo-client','calendar.events'));
assert.equal(googleRequests,2);
console.log('OK Google simulado, lectura independiente y denegación de escritura');

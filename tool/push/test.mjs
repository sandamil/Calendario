import webpush from 'web-push';
import {generateKeyPairSync, randomBytes} from 'node:crypto';
import {spawn} from 'node:child_process';
import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {DatabaseSync} from 'node:sqlite';

const keys=webpush.generateVAPIDKeys();
const dir=mkdtempSync(join(tmpdir(),'agenda-push-'));
const file=join(dir,'test.db');
const origin='https://example.invalid';
const server=spawn(process.execPath,['service.mjs','serve'],{cwd:new URL('.',import.meta.url),env:{
  PUSH_DB:file,PUSH_ORIGIN:origin,VAPID_PUBLIC:keys.publicKey,VAPID_PRIVATE:keys.privateKey,
  VAPID_CONTACT:'mailto:test@example.invalid',PUSH_PORT:'0'
}});
try {
  const [line]=await once(server.stdout,'data',{signal:AbortSignal.timeout(5000)});
  const url='http://127.0.0.1:'+String(line).trim()+'/devices';
  const client=generateKeyPairSync('ec',{namedCurve:'prime256v1'}).publicKey.export({format:'jwk'});
  const data={endpoint:'https://web.push.apple.com/test',keys:{
    p256dh:Buffer.concat([Buffer.of(4),Buffer.from(client.x,'base64url'),Buffer.from(client.y,'base64url')]).toString('base64url'),auth:randomBytes(16).toString('base64url')}};
  const call=async(method,body=data,site=origin)=>(await fetch(url,{method,headers:{Origin:site,'Content-Type':'application/json'},body:JSON.stringify(body)})).status;
  assert.equal(await call('POST',data,'https://other.invalid'),403);
  assert.equal(await call('POST',{...data,endpoint:'https://example.invalid/x'}),400);
  assert.equal(await call('POST'),204);
  assert.equal(await call('POST'),204);
  const db=new DatabaseSync(file,{readOnly:true});
  const count=()=>db.prepare('SELECT count(*) AS n FROM devices').get().n;
  assert.equal(count(),1);
  const t=Date.now()+600000;
  const reminders=()=>db.prepare('SELECT count(*) AS n FROM reminders').get().n;
  assert.equal(await call('POST',{...data,times:[t,t]}),204);
  assert.equal(await call('POST',{...data,times:[-1]}),400);
  assert.equal(await call('POST',{...data,keys:{...data.keys,auth:randomBytes(16).toString('base64url')},times:[]}),403);
  assert.equal(reminders(),1);
  assert.equal(await call('POST',{...data,times:[]}),204);
  assert.equal(reminders(),0);
  assert.equal(await call('POST',{...data,times:[t]}),204);
  assert.equal(await call('DELETE'),204);
  assert.equal(count(),0); assert.equal(reminders(),0);
  db.close();
  console.log('OK alta, duplicado, origen, destino y baja. Sin envíos.');
} finally {
  server.kill();
  if(server.exitCode===null && !server.signalCode) await once(server,'exit');
  rmSync(dir,{recursive:true,force:true});
}

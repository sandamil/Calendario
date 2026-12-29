// Node 24. Solo el operador local puede enviar. No hay ruta HTTP de envío.
import {createServer} from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {isAbsolute} from 'node:path';
import webpush from 'web-push';

const {PUSH_DB, PUSH_ORIGIN, VAPID_PUBLIC, VAPID_PRIVATE, VAPID_CONTACT} = process.env;
if (!PUSH_DB || !isAbsolute(PUSH_DB) || new URL(PUSH_ORIGIN).origin !== PUSH_ORIGIN) {
  throw Error('Configura PUSH_DB y PUSH_ORIGIN');
}
process.umask(0o077);
const db = new DatabaseSync(PUSH_DB);
db.exec('CREATE TABLE IF NOT EXISTS devices(endpoint TEXT PRIMARY KEY, subscription TEXT NOT NULL, last_id TEXT)');
const remove = db.prepare('DELETE FROM devices WHERE endpoint=? AND subscription=?');
function validate(input) {
  const {endpoint, keys:{auth,p256dh}} = input;
  const url = new URL(endpoint);
  if (!['https://web.push.apple.com','https://fcm.googleapis.com','https://updates.push.services.mozilla.com'].includes(url.origin)
      || url.username || url.password || url.hash || url.href !== endpoint ||
      typeof auth !== 'string' || typeof p256dh !== 'string' ||
      !/^[\w-]{22}$/.test(auth) || !/^[\w-]{87}$/.test(p256dh)) throw Error();
  return {endpoint,keys:{auth,p256dh}};
}

if (process.argv[2] === 'serve') {
  createServer(async (req,res)=>{
    const end = code => {res.writeHead(code);res.end();};
    if(req.url!=='/devices' || req.headers.origin!==PUSH_ORIGIN) return end(403);
    res.setHeader('Access-Control-Allow-Origin',PUSH_ORIGIN);
    res.setHeader('Access-Control-Allow-Headers','Content-Type');
    res.setHeader('Access-Control-Allow-Methods','POST, DELETE, OPTIONS');
    if(req.method==='OPTIONS') return end(204);
    if(!['POST','DELETE'].includes(req.method) || req.headers['content-type']!=='application/json') return end(400);
    try {
      let raw='';
      for await(const part of req){raw+=part;if(raw.length>4096)return end(413);}
      const sub=validate(JSON.parse(raw));
      const data=JSON.stringify(sub);
      if(req.method==='DELETE') remove.run(sub.endpoint,data);
      else {
        webpush.generateRequestDetails(sub,'test',{vapidDetails:{subject:VAPID_CONTACT,publicKey:VAPID_PUBLIC,privateKey:VAPID_PRIVATE}});
        db.prepare('INSERT OR IGNORE INTO devices(endpoint,subscription) VALUES (?,?)').run(sub.endpoint,data);
        if(db.prepare('SELECT subscription FROM devices WHERE endpoint=?').get(sub.endpoint)?.subscription!==data) return end(409);
      }
      end(204);
    } catch {end(400);}
  }).listen(Number(process.env.PUSH_PORT??8787),'127.0.0.1',function(){ console.log(this.address().port); });
} else if(process.argv[2]==='send' && /^[a-zA-Z0-9_-]{1,32}$/.test(process.argv[3]??'')){
  const id=process.argv[3];
  webpush.setVapidDetails(VAPID_CONTACT,VAPID_PUBLIC,VAPID_PRIVATE);
  for(const row of db.prepare('SELECT * FROM devices WHERE last_id IS NOT ?').all(id)){
    try{
      const sub=validate(JSON.parse(row.subscription));
      await webpush.sendNotification(sub,JSON.stringify({id}),{TTL:86400,topic:id,timeout:10000});
      db.prepare('UPDATE devices SET last_id=? WHERE endpoint=?').run(id,row.endpoint);
    }catch(error){
      if([404,410].includes(error.statusCode)) remove.run(row.endpoint,row.subscription);
      else {console.error('Entrega pendiente',error.statusCode??'red');process.exitCode=1;}
    }
  }
} else throw Error('Usa serve o send ID');

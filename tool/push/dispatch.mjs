import webpush from 'web-push';
const {TOKEN,PUBLIC,PRIVATE}=process.env;
if(!TOKEN || !PUBLIC || !PRIVATE) throw Error('Configuración incompleta');
webpush.setVapidDetails('mailto:ajatsoft@gmail.com',PUBLIC,PRIVATE);
async function rpc(args,name='planner_dispatch'){
  const res=await fetch('https://pwxvpehlzqfoeitwpidr.supabase.co/rest/v1/rpc/'+name,{
    method:'POST',redirect:'error',signal:AbortSignal.timeout(12000),
    headers:{'Content-Type':'application/json',apikey:'sb_publishable_6d10fwFAJJ-mRI3k0IeF8A_byo2LjH1'},
    body:JSON.stringify({token:TOKEN,...args})
  });
  if(!res.ok)throw Error('RPC '+res.status);
  return res.json();
}
const allowed=['https://web.push.apple.com','https://fcm.googleapis.com','https://updates.push.services.mozilla.com'];
if(process.argv.includes('--release') || new Date().getUTCMinutes()===0){
  try{
    const response=await fetch('https://sandamil.github.io/Calendario/offline.js',{signal:AbortSignal.timeout(9000)});
    const version=(await response.text()).match(/const version = prefix [+] "([a-f0-9]{64})"/)?.[1];
    if(response.ok&&version)console.log('Version',await rpc({version},'planner_release'));
  }catch{console.error('No se pudo comprobar la publicación');}
}
const jobs=await rpc({claim:!process.argv.includes('--check')});
const done=[],expired=[];
await Promise.all(jobs.map(async ({id,kind,sub})=>{
  try {
    const url=new URL(sub.endpoint);
    if(!allowed.includes(url.origin)||url.username||url.password||url.hash||url.href!==sub.endpoint){expired.push(id);return;}
    const tag=kind+'_'+id.replaceAll('-','').slice(0,16);
    await webpush.sendNotification(sub,JSON.stringify({id:tag}),{TTL:900,topic:tag,timeout:10000});
    done.push(id);
  }catch(e){
    if([404,410].includes(e.statusCode)) expired.push(id);
    else console.error('Reintento pendiente',e.statusCode??'red');
  }
}));
if(done.length+expired.length)await rpc({done,expired});
console.log('OK',jobs.length,done.length,expired.length);

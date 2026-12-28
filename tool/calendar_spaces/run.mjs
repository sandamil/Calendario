import {PGlite} from '@electric-sql/pglite'
import fs from 'node:fs'
import assert from 'node:assert/strict'
const db=new PGlite()
const exec=async s=>{try{return await db.exec(s)}catch(e){console.error(e.message,e.position,e.where);process.exit(1)}}
await exec(`create role authenticated;create role anon;create schema auth;create table auth.users(id uuid primary key); create function auth.uid()returns uuid language sql as $$select current_setting('qa.uid')::uuid$$; grant usage on schema auth to authenticated; create publication supabase_realtime;`)
const uid=i=>'00000000-0000-4000-8000-00000000000'+i
for(let i=1;i<=4;i++)await exec(`insert into auth.users values('${uid(i)}')`)
const login=i=>exec(`set role authenticated;set qa.uid='${uid(i)}'`)
const val=async sql=>Object.values((await db.query(sql)).rows[0])[0]
for(const f of fs.readdirSync('supabase/migrations').sort()){
 if(f.endsWith('_calendar_spaces.sql')){
 await login(1);await val("select public.create_shared_calendar('Anterior',repeat('a',64))");await login(2);await val("select public.join_shared_calendar(repeat('a',64))");await exec('reset role')}
 await exec(fs.readFileSync('supabase/migrations/'+f,'utf8'))
}
const rpc=async(op,args={})=>(await db.query('select public.calendar_spaces($1,$2) v',[op,JSON.stringify(args)])).rows[0].v
await login(1)
const old=(await rpc('list')).calendars[0]
assert.equal(old.name,'Anterior');assert.equal(old.members.length,1)
const ids=[]
for(const name of ['Personal','Familia','Trabajo'])ids.push((await rpc('create',{name,color:'#abcdef'})).id)
const group=(await rpc('group',{name:'Familia'})).id
const ana=await rpc('person',{name:'Ana'}),luis=await rpc('person',{name:'Luis'})
await rpc('membership',{audience:group,person:ana.id,enabled:true})
const access=(i,audience,level)=>rpc('access',{calendar:ids[i],audience,level})
await access(1,group,2);await access(0,ana.id,1);await access(2,luis.id,1)
const add=i=>val(`select public.save_shared_calendar_shift('${ids[i]}','k',current_date,'M','','08:00','16:00','#fff',0)`)
await add(0);await add(2)
const copy=()=>val(`select public.calendar_copy('${ids[1]}','[{"kind":"note","key":"n1","day":"2027-01-01","title":"QA"}]')`)
assert.equal(await copy(),1);assert.equal(await copy(),0)
await login(3);await rpc('accept',{code:ana.code})
assert.equal((await rpc('list')).calendars.length,2)
await add(1)
assert.equal(await val('select count(*) from public.shared_calendar_shifts'),2)
await assert.rejects(access(2,group,2))
await assert.rejects(val(`select public.save_shared_calendar_shift('${ids[0]}','other',current_date,'M','','08:00','16:00','#fff',0)`))
await login(4);await assert.rejects(copy());await assert.rejects(rpc('accept',{code:ana.code}));await rpc('accept',{code:luis.code})
assert.equal((await rpc('list')).calendars.length,1);assert.equal(await val('select count(*) from public.shared_calendar_shifts'),1)
await login(1);await access(0,ana.id,0);await rpc('membership',{audience:group,person:ana.id,enabled:false})
await login(3);assert.equal((await rpc('list')).calendars.length,0)
await login(2);assert.equal((await rpc('list')).calendars[0].id,old.id)
// The old group, a personal grant and a group grant can overlap.
await login(1)
const member = await rpc('person',{name:'Miembro anterior'})
await login(2)
await rpc('accept',{code:member.code})
const check = async (level, members) => {
  await login(2)
  const calendar = (await rpc('list')).calendars.find(c=>c.id===old.id)
  assert.equal(calendar?.level ?? 0, level)
  assert.equal(await val(`select count(*) from public.shared_calendar_members where calendar_id='${old.id}'`),members)
  await login(1)
}
await check(2,2)
const grant = (audience,level)=>rpc('access',{calendar:old.id,audience,level})
await grant(member.id,1)
await rpc('membership',{audience:group,person:member.id,enabled:true})
await grant(group,2)
await rpc('remove_legacy',{calendar:old.id,person:uid(2)})
await check(2,0)
await grant(group,0)
await check(1,0)
await grant(member.id,0)
await check(0,0)
await grant(group,1)
await check(1,0)
await rpc('membership',{audience:group,person:member.id,enabled:false})
await check(0,0)
await db.close();console.log('OK: legacy, four accounts, direct, group, scoped data, editing, revocation')

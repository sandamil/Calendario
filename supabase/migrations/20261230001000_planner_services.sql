begin;
create index planner_swaps_calendar on public.planner_swaps(calendar_id);
create index planner_swaps_requester on public.planner_swaps(requester);
create function private.planner_limit() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_advisory_xact_lock(hashtext(new.owner_id::text));
 if (select coalesce(sum(octet_length(ciphertext)),0)+octet_length(new.ciphertext)>32000000 or count(*)>=30 from public.planner_vault where owner_id=new.owner_id) then raise exception 'vault quota'; end if;
 return new;
end $$;
create trigger quota before insert on public.planner_vault for each row execute function private.planner_limit();

create table public.planner_state(
 owner_id uuid primary key references auth.users on delete cascade,
 revision bigint not null default 1, payload text not null check(octet_length(payload)<=10000000 and jsonb_typeof(payload::jsonb)='array'));
alter table public.planner_state enable row level security;
revoke all on public.planner_state from public,anon,authenticated;
grant select on public.planner_state to authenticated;
create policy mine on public.planner_state for select to authenticated using(owner_id=(select auth.uid()));
create function public.planner_save(expected bigint, body text) returns bigint language plpgsql security definer set search_path='' as $$
declare v bigint;
begin
 if auth.uid() is null then raise exception 'authentication required'; end if;
 if expected=0 then
 insert into public.planner_state(owner_id,payload) values(auth.uid(),body) on conflict do nothing returning revision into v;
 else
 update public.planner_state set payload=body,revision=revision+1 where owner_id=auth.uid() and revision=expected returning revision into v;
 end if;
 if v is null then raise exception 'revision conflict'; end if;
 return v;
end $$;

create table private.push_devices(id uuid primary key default gen_random_uuid(),account uuid not null references auth.users on delete cascade, sub jsonb not null, unique(sub));
create index push_account on private.push_devices(account);
create table private.push_jobs(id uuid primary key default gen_random_uuid(),device uuid not null references private.push_devices on delete cascade, due timestamptz not null,kind text not null, lease timestamptz,unique(device,due,kind));
create index push_due on private.push_jobs(due);
create table private.push_config(digest text primary key);
revoke all on private.push_devices,private.push_jobs,private.push_config from public,anon,authenticated;
alter table private.push_devices enable row level security;
alter table private.push_jobs enable row level security;
alter table private.push_config enable row level security;
create function public.planner_device(action text, subscription jsonb, times bigint[] default null) returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); d uuid; s jsonb;
begin
 if u is null or subscription is null or octet_length(subscription::text)>2600 or
 coalesce(subscription->>'endpoint','') !~ '^https://(web[.]push[.]apple[.]com|fcm[.]googleapis[.]com|updates[.]push[.]services[.]mozilla[.]com)/[^[:space:]]+$'
 or coalesce(subscription#>>'{keys,auth}','') !~ '^[A-Za-z0-9_-]{22}$' or coalesce(subscription#>>'{keys,p256dh}','') !~ '^[A-Za-z0-9_-]{87}$' then raise exception 'invalid subscription'; end if;
 s:=jsonb_build_object('endpoint',subscription->>'endpoint','keys',jsonb_build_object('auth',subscription#>>'{keys,auth}','p256dh',subscription#>>'{keys,p256dh}'));
 perform pg_advisory_xact_lock(hashtext(u::text));
 select id into d from private.push_devices where account=u and sub=s;
 if action='status' then return d is not null;
 elsif action='disable' then delete from private.push_devices where sub=s; return true;
 elsif action='enable' then
 if d is null then
 if (select count(*) from private.push_devices where account=u)>=8 then raise exception 'device quota'; end if;
 delete from private.push_devices where sub=s;
 insert into private.push_devices(account,sub) values(u,s);
 end if;
 elsif action='schedule' and d is not null and cardinality(times)<=64 then
 delete from private.push_jobs where device=d and kind='agenda';
 insert into private.push_jobs(device,due,kind) select d,to_timestamp(t/1000.0),'agenda' from unnest(times)t where to_timestamp(t/1000.0) between now() and now()+interval '8 days' on conflict do nothing;
 else raise exception 'invalid device action'; end if;
 return true;
end $$;
create function public.planner_dispatch(token text, done uuid[] default '{}', expired uuid[] default '{}', claim boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select from private.push_config where digest=encode(sha256(convert_to(token,'UTF8')),'hex')) then raise exception 'denied'; end if;
 delete from private.push_devices where id in(select device from private.push_jobs where id=any(expired));
 delete from private.push_jobs where id=any(done) or due<now()-interval '15 minutes';
 if not claim then return '[]'::jsonb; end if;
 with jobs as (update private.push_jobs set lease=now()+interval '3 minutes' where id in
 (select id from private.push_jobs where due<=now() and (lease is null or lease<now()) order by due limit 20 for update skip locked) returning *)
 select coalesce(jsonb_agg(jsonb_build_object('id',j.id,'kind',j.kind,'sub',d.sub)),'[]') into result from jobs j join private.push_devices d on d.id=j.device; return result;
end $$;
create function private.notify_planner() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='planner_swaps' then
 insert into private.push_jobs(device,due,kind) select id,date_trunc('minute',now()),'swap' from private.push_devices where account in (new.requester,new.recipient_id) and account<>auth.uid() on conflict do nothing;
 elsif tg_table_name='calendar_rights' then
 insert into private.push_jobs(device,due,kind) select id,date_trunc('minute',now()),'invite' from private.push_devices where private.space_level(new.calendar_id,account)>0 and account<>auth.uid() on conflict do nothing;
 else
 insert into private.push_jobs(device,due,kind) select id,date_trunc('minute',now()),'change' from private.push_devices where private.space_level(new.calendar_id,account)>0 and account<>auth.uid() on conflict do nothing;
 end if;
 return new;
end $$;
create trigger planner_swap_event after insert or update on public.planner_swaps for each row execute function private.notify_planner();
create trigger planner_shift_event after insert or update on public.shared_calendar_shifts for each row execute function private.notify_planner();
create trigger planner_note_event after insert or update on public.shared_calendar_notes for each row execute function private.notify_planner();
create trigger planner_right_event after insert or update on private.calendar_rights for each row execute function private.notify_planner();
revoke all on function public.planner_dispatch(text,uuid[],uuid[],boolean),public.planner_device(text,jsonb,bigint[]),public.planner_save(bigint,text),private.notify_planner(),private.planner_limit() from public,anon,authenticated;
grant execute on function public.planner_device(text,jsonb,bigint[]),public.planner_save(bigint,text) to authenticated;
grant execute on function public.planner_dispatch(text,uuid[],uuid[],boolean) to anon;
commit;

-- Additive. Existing editors retain their rights until an owner sets limits.
set local lock_timeout='3s';
create table private.space_limits(
 calendar_id uuid, audience uuid, mask smallint not null check(mask between 0 and 7),
 primary key(calendar_id,audience),
 foreign key(calendar_id,audience) references private.calendar_rights on delete cascade
);
create table private.space_activity(
 seq bigint generated always as identity primary key,
 calendar_id uuid not null references public.shared_calendars on delete cascade,
 who uuid references auth.users on delete set null,
 at_time timestamptz not null default clock_timestamp(), kind text not null,
 item text not null, action text not null, revision bigint not null
);
create index space_activity_recent on private.space_activity(calendar_id,seq desc);
create index space_activity_actor on private.space_activity(who);
create table private.space_patterns(
 id uuid primary key default gen_random_uuid(),
 calendar_id uuid not null references public.shared_calendars on delete cascade,
 creator uuid not null references auth.users on delete cascade,
 label text not null check(length(label) between 1 and 80),
 pattern jsonb not null check(jsonb_typeof(pattern)='array' and jsonb_array_length(pattern) between 1 and 366 and octet_length(pattern::text)<160000),
 created timestamptz not null default now(),unique(calendar_id,creator,label)
);
create index space_patterns_creator on private.space_patterns(creator);
alter table private.space_activity enable row level security;
alter table private.space_patterns enable row level security;
alter table private.space_limits enable row level security;
revoke all on private.space_activity, private.space_patterns,private.space_limits from public,anon,authenticated;
create function private.space_mask(cid uuid,u uuid) returns integer
language sql stable security definer set search_path='' as $$
 select case when private.space_level(cid,u)=3 or exists(
 select from public.shared_calendar_members where calendar_id=cid and user_id=u) then 7
 else coalesce((select bit_or(coalesce(l.mask,7)::integer)
 from private.calendar_rights r join public.shared_calendars c on c.id=r.calendar_id
 join private.calendar_audiences p on p.owner_id=c.owner_id and p.account=u
 left join private.space_limits l using(calendar_id,audience)
 where r.calendar_id=cid and r.permission=2 and (r.audience=p.id or exists(
 select from private.calendar_group_people g where g.team=r.audience and g.person=p.id))),0) end
$$;
revoke all on function private.space_mask(uuid,uuid) from public,anon,authenticated;

-- AFTER distinguishes actual INSERT from ON CONFLICT UPDATE. A denial rolls back the statement.
create function private.record_space_change() returns trigger
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); flag int; op text;
begin
 if tg_op='UPDATE' and (old.calendar_id<>new.calendar_id or old.sync_key<>new.sync_key) then
 raise exception 'immutable_identity' using errcode='42501';end if;
 if new.is_deleted then flag:=4;op:='Eliminar';
 elsif tg_op='INSERT' then flag:=1;op:='Añadir';
 elsif old.is_deleted then flag:=2;op:='Restaurar';
 else flag:=2;op:='Editar';end if;
 if u is not null and (private.space_mask(new.calendar_id,u)&flag)=0 then
 raise exception 'operation_not_allowed' using errcode='42501';end if;
 insert into private.space_activity(calendar_id,who,kind,item,action,revision)
 values(new.calendar_id,u,case when tg_table_name='shared_calendar_shifts' then 'Turno' else 'Nota' end,
 new.sync_key,op,new.revision);
 return new;
end $$;
revoke all on function private.record_space_change() from public,anon,authenticated;
create trigger record_shift_change after insert or update on public.shared_calendar_shifts for each row execute function private.record_space_change();
create trigger record_note_change after insert or update on public.shared_calendar_notes for each row execute function private.record_space_change();

create function private.space_tools(cid uuid,op text,args jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();lvl int:=private.space_level(cid,u);aid uuid;bits int;res jsonb;
begin
 if u is null or coalesce(lvl,0)<1 then raise exception 'access_required' using errcode='42501';end if;
 if op='access' then
 if lvl<>3 then raise exception 'owner_required' using errcode='42501';end if;
 aid:=(args->>'audience')::uuid;bits:=(args->>'mask')::int;
 if bits is null or bits not between 0 and 7 then raise exception 'invalid_mask';end if;
 perform private.calendar_spaces('access',jsonb_build_object('calendar',cid,'audience',aid,'level',case when bits=0 then 1 else 2 end));
 insert into private.space_limits values(cid,aid,bits) on conflict(calendar_id,audience) do update set mask=excluded.mask;
 elsif op='limits' then
 if lvl<>3 then raise exception 'owner_required' using errcode='42501';end if;
 select jsonb_object_agg(audience,mask) into res from private.space_limits where calendar_id=cid;
 elsif op='history' then
 select jsonb_agg(to_jsonb(h) order by h.seq desc) into res from (
 select a.seq,a.kind,a.action,a.at_time,a.revision,
 case when a.who=u then 'Yo' when c.owner_id=a.who then 'Propietario'
 when a.who is null then 'Sistema'
 else coalesce((select p.label from private.calendar_audiences p where p.owner_id=u and p.account=a.who),
 'Miembro '||left(md5(cid::text||a.who::text),8)) end actor,
 case when a.kind='Turno' then s.shift_date else n.note_date end as event_day
 from private.space_activity a join public.shared_calendars c on c.id=a.calendar_id
 left join public.shared_calendar_shifts s on a.kind='Turno' and s.calendar_id=cid and s.sync_key=a.item
 left join public.shared_calendar_notes n on a.kind='Nota' and n.calendar_id=cid and n.sync_key=a.item
 where a.calendar_id=cid and a.seq<coalesce((args->>'before')::bigint,9223372036854775807)
 order by a.seq desc limit 100)h;
 elsif op='publish' then
 if (private.space_mask(cid,u)&1)=0 then raise exception 'create_required' using errcode='42501';end if;
 insert into private.space_patterns(calendar_id,creator,label,pattern) values(cid,u,trim(args->>'name'),args->'pattern');
 elsif op='remove_pattern' then
 delete from private.space_patterns where calendar_id=cid and id=(args->>'id')::uuid
 and (lvl=3 or (creator=u and (private.space_mask(cid,u)&4)>0));
 if not found then raise exception 'delete_required' using errcode='42501';end if;
 elsif op='patterns' then
 select jsonb_agg(to_jsonb(p)) into res from (select id,label,pattern,creator=u mine from private.space_patterns
 where calendar_id=cid order by created desc limit 50)p;
 elsif op='mask' then return to_jsonb(private.space_mask(cid,u));
 else raise exception 'invalid_operation';end if;
 return coalesce(res,case when op='limits' then '{}'::jsonb else '[]'::jsonb end);
end $$;
create function public.space_tools(cid uuid,op text,args jsonb default '{}') returns jsonb
language sql security invoker set search_path='' as $$select private.space_tools(cid,op,args)$$;
revoke all on function public.space_tools(uuid,text,jsonb),private.space_tools(uuid,text,jsonb) from public,anon;
grant execute on function public.space_tools(uuid,text,jsonb),private.space_tools(uuid,text,jsonb) to authenticated;

-- An older client can change an audience back to read-only. Do not retain obsolete restrictions.
create function private.clear_space_limits() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.permission=1 then
 delete from private.space_limits where calendar_id=new.calendar_id and audience=new.audience;
 end if;
 return new;
end $$;
revoke all on function private.clear_space_limits() from public,anon,authenticated;
create trigger clear_space_limits after update of permission on private.calendar_rights for each row execute function private.clear_space_limits();

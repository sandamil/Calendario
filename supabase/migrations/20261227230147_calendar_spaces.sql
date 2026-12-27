-- Additive migration. shared_calendar_members remains the single legacy
-- offline binding. Multiple spaces use independent UUIDs and audiences.
alter table public.shared_calendars add column display_color text not null default '#FF9800'
 check(display_color ~ '^#[0-9a-fA-F]{6}$');

create table private.calendar_audiences(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users on delete cascade,
 label text not null check(length(btrim(label)) between 1 and 80),
 kind text not null check(kind in ('person','group')),
 account uuid references auth.users on delete cascade,
 invitation uuid unique, expires timestamptz,
 unique(owner_id,account), check(account is null or (kind='person' and account<>owner_id))
);
create table private.calendar_group_people(
 team uuid references private.calendar_audiences on delete cascade,
 person uuid references private.calendar_audiences on delete cascade,
 primary key(team,person)
);
create table private.calendar_rights(
 calendar_id uuid references public.shared_calendars on delete cascade,
 audience uuid references private.calendar_audiences on delete cascade,
 permission integer not null check(permission in (1,2)),
 primary key(calendar_id,audience)
);
revoke all on private.calendar_audiences,private.calendar_group_people,private.calendar_rights from public,anon,authenticated;

create function private.space_level(cid uuid,uid uuid) returns integer
language sql stable security definer set search_path='' as $$
 select case
 when exists(select from public.shared_calendars where id=cid and owner_id=uid) then 3
 when exists(select from public.shared_calendar_members where calendar_id=cid and user_id=uid) then 2
 else coalesce((select max(r.permission) from private.calendar_rights r
 join public.shared_calendars c on c.id=r.calendar_id
 join private.calendar_audiences p on p.owner_id=c.owner_id and p.account=uid
 where r.calendar_id=cid and (r.audience=p.id or exists(
 select from private.calendar_group_people g where g.team=r.audience and g.person=p.id))),0) end
$$;
revoke all on function private.space_level(uuid,uuid) from public,anon,authenticated;
create or replace function private.is_calendar_member(p_calendar_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select private.space_level(p_calendar_id,auth.uid())>0
$$;
create function private.space_editor(cid uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select private.space_level(cid,auth.uid())>=2
$$;
revoke all on function private.space_editor(uuid) from public,anon;
grant execute on function private.space_editor(uuid) to authenticated;
do $$
declare t text;
begin
 foreach t in array array['shared_calendar_shifts','shared_calendar_notes'] loop
 execute format('create policy editor_insert on public.%I as restrictive for insert to authenticated with check(private.space_editor(calendar_id))',t);
 execute format('create policy editor_update on public.%I as restrictive for update to authenticated using(private.space_editor(calendar_id)) with check(private.space_editor(calendar_id))',t);
 end loop;
end $$;

create function private.calendar_spaces(op text, args jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 u uuid:=auth.uid(); cid uuid:=(args->>'calendar')::uuid; aid uuid:=(args->>'audience')::uuid;
 pid uuid:=(args->>'person')::uuid; lvl int:=(args->>'level')::integer;
 label_in text:=trim(args->>'name'); token uuid; owner_uid uuid;
begin
 if u is null then raise exception 'authentication_required'; end if;
 if op='list' then
 return jsonb_build_object(
 'calendars',coalesce((select jsonb_agg(jsonb_build_object(
 'id',c.id,'name',c.calendar_name,'color',c.display_color,'level',private.space_level(c.id,u),
 'legacy',exists(select from public.shared_calendar_members m where m.calendar_id=c.id and m.user_id=u),
 'members',case when c.owner_id=u then (select jsonb_agg(m.user_id) from public.shared_calendar_members m where m.calendar_id=c.id and m.user_id<>u) end,
 'rights',case when c.owner_id=u then (select jsonb_object_agg(audience,permission) from private.calendar_rights where calendar_id=c.id) end
 ) order by c.created_at,c.id) from public.shared_calendars c where private.space_level(c.id,u)>0),'[]'::jsonb),
 'audiences',coalesce((select jsonb_agg(jsonb_build_object(
 'id',a.id,'name',a.label,'kind',a.kind,'account',a.account,
 'people',(select jsonb_agg(person) from private.calendar_group_people where team=a.id)
 ) order by a.label,a.id) from private.calendar_audiences a where a.owner_id=u),'[]'::jsonb));
 elsif op='create' then
 insert into public.shared_calendars(owner_id,calendar_name,display_color)
 values(u,label_in,args->>'color') returning id into cid;
 return jsonb_build_object('id',cid);
 elsif op='accept' then
 update private.calendar_audiences set account=u, invitation=null,expires=null
 where invitation=(args->>'code')::uuid and expires>now() and owner_id<>u and account is null
 returning owner_id into owner_uid;
 if not found then raise exception 'expired_invitation'; end if;
 elsif op in ('person','group') then
 insert into private.calendar_audiences(owner_id,label,kind) values(u,label_in,op) returning id into aid;
 elsif op='remove_legacy' then
 if private.space_level(cid,u)<>3 or pid=u then raise exception 'owner_required'; end if;
 delete from public.shared_calendar_members where calendar_id=cid and user_id=pid and role='member';
 update private.shared_calendar_invites set revoked_at=now() where calendar_id=cid and revoked_at is null;
 else
 perform 1 from private.calendar_audiences where id=aid and owner_id=u for update;
 if not found then raise exception 'owner_required'; end if;
 if op='remove' then
 delete from private.calendar_audiences where id=aid;
 elsif op='access' then
 if private.space_level(cid,u)<>3 then raise exception 'owner_required'; end if;
 if lvl=0 then delete from private.calendar_rights where calendar_id=cid and audience=aid;
 else insert into private.calendar_rights values(cid,aid,lvl)
 on conflict(calendar_id,audience) do update set permission=excluded.permission; end if;
 elsif op='membership' then
 if not exists(select from private.calendar_audiences where id=aid and kind='group')
 or not exists(select from private.calendar_audiences where id=pid and kind='person' and owner_id=u)
 then raise exception 'invalid_membership'; end if;
 if (args->>'enabled')::boolean then insert into private.calendar_group_people values(aid,pid) on conflict do nothing;
 else delete from private.calendar_group_people where team=aid and person=pid; end if;
 elsif op<>'invite' then raise exception 'invalid_action'; end if;
 end if;
 if op in ('invite','person') then
 update private.calendar_audiences set invitation=gen_random_uuid(),expires=now()+interval '48 hours'
 where id=aid and owner_id=u and kind='person' and account is null returning invitation into token;
 if not found then raise exception 'invalid_invitation'; end if;
 return jsonb_build_object('id',aid,'code',token);
 end if;
 return jsonb_build_object('id',aid);
end $$;
create function public.calendar_spaces(op text,args jsonb default '{}'::jsonb) returns jsonb
language sql security invoker set search_path='' as $$select private.calendar_spaces(op,args)$$;
revoke all on function private.calendar_spaces(text,jsonb),public.calendar_spaces(text,jsonb) from public,anon;
grant execute on function private.calendar_spaces(text,jsonb),public.calendar_spaces(text,jsonb) to authenticated;

-- Explicit copy, scoped to one destination. Repeating the same import
-- never overwrites edits or resurrects deleted events.
create function public.calendar_copy(destination uuid, items jsonb) returns integer
language plpgsql security invoker set search_path='' as $$
declare n integer; m integer;
begin
 if not private.space_editor(destination) then raise exception 'editor_required'; end if;
 if jsonb_array_length(items)>10000 then raise exception 'too_many_events'; end if;
 insert into public.shared_calendar_shifts(calendar_id,sync_key,shift_date,title,description,start_hour,end_hour,color,updated_by)
 select destination,'copy/'||auth.uid()||'/'||(e->>'key'),(e->>'day')::date,e->>'title',e->>'description',e->>'start',e->>'end',e->>'color',auth.uid()
 from jsonb_array_elements(items) e where e->>'kind'='shift' on conflict do nothing;
 get diagnostics n = row_count;
 insert into public.shared_calendar_notes(calendar_id,sync_key,note_date,title,content,site,start_time_ms,end_time_ms,updated_by)
 select destination,'copy/'||auth.uid()||'/'||(e->>'key'),(e->>'day')::date,e->>'title',coalesce(e->>'content',''),e->>'site',(e->>'start')::bigint,(e->>'end')::bigint,auth.uid()
 from jsonb_array_elements(items) e where e->>'kind'='note' on conflict do nothing;
 get diagnostics m = row_count;
 return n+m;
end $$;
revoke all on function public.calendar_copy(uuid,jsonb) from public,anon;
grant execute on function public.calendar_copy(uuid,jsonb) to authenticated;

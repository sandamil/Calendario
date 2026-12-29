begin;
create table public.planner_vault(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now(),
 ciphertext text not null check(octet_length(ciphertext) between 50 and 16000000)
);
create index planner_vault_owner on public.planner_vault(owner_id,created_at desc);
alter table public.planner_vault enable row level security;
revoke all on public.planner_vault from public,anon,authenticated;
grant select,insert(owner_id,ciphertext),delete on public.planner_vault to authenticated;
create policy mine on public.planner_vault to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());

create table public.planner_swaps(
 id uuid primary key default gen_random_uuid(),
 calendar_id uuid not null references public.shared_calendars(id) on delete cascade,
 requester uuid not null references auth.users(id) on delete cascade,
 recipient_id uuid not null references auth.users(id) on delete cascade,
 first_key text not null, second_key text not null,
 first_rev bigint not null,second_rev bigint not null,
 summary text not null, status text not null default 'pending',
 created_at timestamptz not null default now(), resolved_at timestamptz,
 check(requester<>recipient_id and first_key<>second_key)
);
create index planner_swaps_inbox on public.planner_swaps(recipient_id,created_at desc);
alter table public.planner_swaps enable row level security;
revoke all on public.planner_swaps from public,anon,authenticated;
grant select on public.planner_swaps to authenticated;
create policy participants on public.planner_swaps for select to authenticated
 using (auth.uid() in (requester,recipient_id) and private.is_calendar_member(calendar_id));

create function public.planner_request(cid uuid,recipient uuid,a text,b text,ra bigint,rb bigint)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); rid uuid;
begin
 if u is null or private.space_level(cid,u)<2 or private.space_level(cid,recipient)<2 then raise exception 'permission required'; end if;
 insert into public.planner_swaps(calendar_id,requester,recipient_id,first_key,second_key,first_rev,second_rev,summary)
 select cid,u,recipient,a,b,ra,rb,concat(x.shift_date,' ',x.title,' ↔ ',y.shift_date,' ',y.title)
 from public.shared_calendar_shifts x join public.shared_calendar_shifts y on x.calendar_id=y.calendar_id
 where x.calendar_id=cid and x.sync_key=a and y.sync_key=b and not x.is_deleted and not y.is_deleted
 and x.revision=ra and y.revision=rb and x.shift_date<>y.shift_date returning id into rid;
 if rid is null then raise exception 'stale'; end if;
 return rid;
end $$;

create function public.planner_resolve(request_id uuid,accept_swap boolean)
returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r public.planner_swaps; da date; db date;
begin
 select * into strict r from public.planner_swaps where id=request_id and status='pending' for update;
 if u is null or u not in (r.recipient_id,r.requester) or accept_swap is null then raise exception 'permission required'; end if;
 if accept_swap then
  if u<>r.recipient_id or private.space_level(r.calendar_id,u)<2 or private.space_level(r.calendar_id,r.requester)<2 then raise exception 'permission required'; end if;
  perform 1 from public.shared_calendar_shifts where calendar_id=r.calendar_id and sync_key in (r.first_key,r.second_key) order by sync_key for update;
  select shift_date into strict da from public.shared_calendar_shifts where calendar_id=r.calendar_id and sync_key=r.first_key and revision=r.first_rev and not is_deleted;
  select shift_date into strict db from public.shared_calendar_shifts where calendar_id=r.calendar_id and sync_key=r.second_key and revision=r.second_rev and not is_deleted;
  update public.shared_calendar_shifts set shift_date=case when sync_key=r.first_key then db else da end,updated_by=u,updated_at=now()
    where calendar_id=r.calendar_id and sync_key in (r.first_key,r.second_key);
 end if;
 update public.planner_swaps set status=case when accept_swap then 'accepted' when u=r.requester then 'cancelled' else 'rejected' end,resolved_at=now() where id=r.id;
end $$;
revoke all on function public.planner_request(uuid,uuid,text,text,bigint,bigint),public.planner_resolve(uuid,boolean) from public,anon,authenticated;
grant execute on function public.planner_request(uuid,uuid,text,text,bigint,bigint),public.planner_resolve(uuid,boolean) to authenticated;
commit;

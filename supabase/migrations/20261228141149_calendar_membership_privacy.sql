set local lock_timeout = '2s';
set local statement_timeout = '10s';

-- Only the existing owner-run RPCs handle contacts and grants.
alter table private.calendar_audiences enable row level security;
alter table private.calendar_group_people enable row level security;
alter table private.calendar_rights enable row level security;

-- Keep the original group's member count working for existing clients.
-- No user ID parameter. Check only the current account, outside recursive RLS.
create function private.in_original_calendar_group(cid uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.shared_calendar_members m
    where m.calendar_id = cid and m.user_id = (select auth.uid())
  )
$$;
revoke all on function private.in_original_calendar_group(uuid) from public, anon;
grant execute on function private.in_original_calendar_group(uuid) to authenticated;
alter policy "Members can read calendar membership"
  on public.shared_calendar_members
  using (private.in_original_calendar_group(calendar_id));

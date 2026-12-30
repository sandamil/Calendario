begin;
create schema planner_internal;
revoke all on schema planner_internal from public,anon,authenticated;
grant usage on schema planner_internal to anon,authenticated;
alter function public.planner_request(uuid,uuid,text,text,bigint,bigint) set schema planner_internal;
alter function public.planner_resolve(uuid,boolean) set schema planner_internal;
alter function public.planner_save(bigint,text) set schema planner_internal;
alter function public.planner_device(text,jsonb,bigint[]) set schema planner_internal;
alter function public.planner_dispatch(text,uuid[],uuid[],boolean) set schema planner_internal;
create function public.planner_request(cid uuid,recipient uuid,a text,b text,ra bigint,rb bigint) returns uuid language sql security invoker set search_path='' as $$select planner_internal.planner_request(cid,recipient,a,b,ra,rb)$$;
create function public.planner_resolve(request_id uuid,accept_swap boolean) returns void language sql security invoker set search_path='' as $$select planner_internal.planner_resolve(request_id,accept_swap)$$;
create function public.planner_save(expected bigint,body text) returns bigint language sql security invoker set search_path='' as $$select planner_internal.planner_save(expected,body)$$;
create function public.planner_device(action text,subscription jsonb,times bigint[] default null) returns boolean language sql security invoker set search_path='' as $$select planner_internal.planner_device(action,subscription,times)$$;
create function public.planner_dispatch(token text,done uuid[] default '{}',expired uuid[] default '{}',claim boolean default false) returns jsonb language sql security invoker set search_path='' as $$select planner_internal.planner_dispatch(token,done,expired,claim)$$;
alter table private.push_config add column release text;
create function planner_internal.planner_release(token text,version text) returns boolean language plpgsql security definer set search_path='' as $$
declare previous text;
begin
 select release into strict previous from private.push_config where digest=encode(sha256(convert_to(token,'UTF8')),'hex') for update;
 if version is null or version !~ '^[a-f0-9]{64}$' or previous=version then return false; end if;
 update private.push_config set release=version where digest=encode(sha256(convert_to(token,'UTF8')),'hex');
 if previous is not null then
 insert into private.push_jobs(device,due,kind) select id,now(),'release' from private.push_devices on conflict do nothing;
 end if;
 return true;
end $$;
create function public.planner_release(token text,version text) returns boolean language sql security invoker set search_path='' as $$select planner_internal.planner_release(token,version)$$;
revoke all on function public.planner_request(uuid,uuid,text,text,bigint,bigint),public.planner_resolve(uuid,boolean),public.planner_save(bigint,text),public.planner_device(text,jsonb,bigint[]),public.planner_dispatch(text,uuid[],uuid[],boolean),public.planner_release(text,text),planner_internal.planner_release(text,text) from public,anon,authenticated;
grant execute on function public.planner_request(uuid,uuid,text,text,bigint,bigint),public.planner_resolve(uuid,boolean),public.planner_save(bigint,text),public.planner_device(text,jsonb,bigint[]) to authenticated;
grant execute on function public.planner_dispatch(text,uuid[],uuid[],boolean),public.planner_release(text,text),planner_internal.planner_release(text,text) to anon;
commit;

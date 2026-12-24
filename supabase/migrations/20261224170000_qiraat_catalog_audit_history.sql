-- Phase 23: immutable audit history for qiraat catalogue entities.
begin;

create table public.qiraat_catalog_change_log (
  id bigint generated always as identity primary key,
  entity_kind text not null check (entity_kind in ('imam','narrator','transmission_path')),
  entity_id uuid not null,
  operation text not null check (operation in ('INSERT','UPDATE','DELETE')),
  before_state jsonb,
  after_state jsonb,
  actor_user_id uuid references public.users(id) on delete set null,
  change_reason text,
  request_id text,
  occurred_at timestamptz not null default now(),
  constraint qiraat_catalog_change_log_state_check check (
    (operation = 'INSERT' and before_state is null and after_state is not null)
    or (operation = 'UPDATE' and before_state is not null and after_state is not null)
    or (operation = 'DELETE' and before_state is not null and after_state is null)
  )
);

create index qiraat_catalog_change_log_entity_idx
  on public.qiraat_catalog_change_log(entity_kind, entity_id, occurred_at desc);
create index qiraat_catalog_change_log_occurred_idx
  on public.qiraat_catalog_change_log(occurred_at desc);

alter table public.qiraat_catalog_change_log enable row level security;
revoke all on table public.qiraat_catalog_change_log from anon, authenticated, service_role;
grant select on table public.qiraat_catalog_change_log to authenticated;

create policy qiraat_catalog_change_log_manager_read
on public.qiraat_catalog_change_log
for select to authenticated
using ((select private.has_permission('qiraat.catalog.manage')));

create or replace function private.guard_approved_qiraat_catalog_change()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if old.content_state = 'approved'::public.content_status then
    raise exception 'Approved qiraat catalogue records are immutable; submit a reviewed correction instead.'
      using errcode = '55000';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;

revoke all on function private.guard_approved_qiraat_catalog_change() from public, anon, authenticated, service_role;

create trigger qiraat_imams_guard_approved
before update or delete on public.qiraat_imams
for each row execute function private.guard_approved_qiraat_catalog_change();

create trigger qiraat_narrators_guard_approved
before update or delete on public.qiraat_narrators
for each row execute function private.guard_approved_qiraat_catalog_change();

create trigger transmission_paths_guard_approved
before update or delete on public.transmission_paths
for each row execute function private.guard_approved_qiraat_catalog_change();

create or replace function private.capture_qiraat_catalog_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_entity_kind text;
  v_before jsonb;
  v_after jsonb;
  v_entity_id uuid;
  v_headers jsonb;
begin
  v_entity_kind := case tg_table_name
    when 'qiraat_imams' then 'imam'
    when 'qiraat_narrators' then 'narrator'
    when 'transmission_paths' then 'transmission_path'
    else null
  end;

  if v_entity_kind is null then
    raise exception 'Unsupported qiraat catalogue audit target';
  end if;

  v_headers := coalesce(nullif(current_setting('request.headers', true), '')::jsonb, '{}'::jsonb);

  if tg_op = 'INSERT' then
    v_after := to_jsonb(new);
    v_entity_id := new.id;
  elsif tg_op = 'UPDATE' then
    v_before := to_jsonb(old);
    v_after := to_jsonb(new);
    v_entity_id := new.id;
  else
    v_before := to_jsonb(old);
    v_entity_id := old.id;
  end if;

  insert into public.qiraat_catalog_change_log (
    entity_kind, entity_id, operation, before_state, after_state,
    actor_user_id, change_reason, request_id
  ) values (
    v_entity_kind,
    v_entity_id,
    tg_op,
    v_before,
    v_after,
    private.current_user_id(),
    nullif(btrim(v_headers ->> 'x-change-reason'), ''),
    nullif(btrim(v_headers ->> 'x-request-id'), '')
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;

revoke all on function private.capture_qiraat_catalog_change() from public, anon, authenticated, service_role;

create trigger qiraat_imams_audit
after insert or update or delete on public.qiraat_imams
for each row execute function private.capture_qiraat_catalog_change();

create trigger qiraat_narrators_audit
after insert or update or delete on public.qiraat_narrators
for each row execute function private.capture_qiraat_catalog_change();

create trigger transmission_paths_audit
after insert or update or delete on public.transmission_paths
for each row execute function private.capture_qiraat_catalog_change();

commit;

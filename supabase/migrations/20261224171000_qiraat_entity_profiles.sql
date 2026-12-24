-- Phase 24: structured scholarly profiles for qiraat catalogue entities.
begin;
alter table public.qiraat_catalog_change_log
  drop constraint qiraat_catalog_change_log_entity_kind_check;
alter table public.qiraat_catalog_change_log
  add constraint qiraat_catalog_change_log_entity_kind_check
  check (entity_kind in ('imam','narrator','transmission_path','entity_profile'));

create table public.qiraat_entity_profiles (
  id uuid primary key default gen_random_uuid(),
  imam_id uuid references public.qiraat_imams(id) on delete cascade,
  narrator_id uuid references public.qiraat_narrators(id) on delete cascade,
  transmission_path_id uuid references public.transmission_paths(id) on delete cascade,
  kunya text, nisbah text, alternate_names text[] not null default '{}',
  era_label text, death_year_hijri text, death_year_ce integer, region text,
  biography text, scholarly_position text, teachers_summary text,
  students_summary text, transmission_summary text, methodological_notes text,
  editorial_notes text,
  profile_status text not null default 'draft'
    check (profile_status in ('draft','under_review','needs_revision','verified','rejected')),
  created_by uuid references public.users(id) on delete set null,
  updated_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint qiraat_entity_profiles_exactly_one_parent check (
    num_nonnulls(imam_id,narrator_id,transmission_path_id)=1
  )
);
create unique index qiraat_entity_profiles_imam_unique on public.qiraat_entity_profiles(imam_id) where imam_id is not null;
create unique index qiraat_entity_profiles_narrator_unique on public.qiraat_entity_profiles(narrator_id) where narrator_id is not null;
create unique index qiraat_entity_profiles_path_unique on public.qiraat_entity_profiles(transmission_path_id) where transmission_path_id is not null;
create index qiraat_entity_profiles_status_idx on public.qiraat_entity_profiles(profile_status,updated_at desc);
alter table public.qiraat_entity_profiles enable row level security;
revoke all on public.qiraat_entity_profiles from anon,authenticated,service_role;
grant select,insert,update on public.qiraat_entity_profiles to authenticated;
create policy qiraat_entity_profiles_manager_read on public.qiraat_entity_profiles for select to authenticated using ((select private.has_permission('qiraat.catalog.manage')));
create policy qiraat_entity_profiles_manager_insert on public.qiraat_entity_profiles for insert to authenticated with check ((select private.has_permission('qiraat.catalog.manage')) and profile_status='draft' and created_by=(select private.current_user_id()));
create policy qiraat_entity_profiles_manager_update on public.qiraat_entity_profiles for update to authenticated using ((select private.has_permission('qiraat.catalog.manage')) and profile_status <> 'verified') with check ((select private.has_permission('qiraat.catalog.manage')) and profile_status in ('draft','under_review','needs_revision','rejected') and updated_by=(select private.current_user_id()));
create or replace function private.prepare_qiraat_entity_profile() returns trigger language plpgsql set search_path='' as $function$
declare v_parent_state public.content_status;
begin
 if tg_op='INSERT' then new.created_by:=private.current_user_id(); new.created_at:=now();
 else new.created_by:=old.created_by; new.created_at:=old.created_at;
  if old.profile_status='verified' then raise exception 'Verified scientific profiles are immutable; use the formal correction workflow.' using errcode='55000'; end if;
 end if;
 if new.imam_id is not null then select content_state into v_parent_state from public.qiraat_imams where id=new.imam_id;
 elsif new.narrator_id is not null then select content_state into v_parent_state from public.qiraat_narrators where id=new.narrator_id;
 else select content_state into v_parent_state from public.transmission_paths where id=new.transmission_path_id; end if;
 if v_parent_state='approved'::public.content_status then raise exception 'Profiles linked to approved catalogue records require the formal correction workflow.' using errcode='55000'; end if;
 new.updated_by:=private.current_user_id(); new.updated_at:=now(); return new;
end; $function$;
revoke all on function private.prepare_qiraat_entity_profile() from public,anon,authenticated,service_role;
create trigger qiraat_entity_profiles_prepare before insert or update on public.qiraat_entity_profiles for each row execute function private.prepare_qiraat_entity_profile();
create or replace function private.audit_qiraat_entity_profile() returns trigger language plpgsql security definer set search_path='' as $function$
declare v_id uuid;
begin
 if tg_op='DELETE' then v_id:=old.id; insert into public.qiraat_catalog_change_log(entity_kind,entity_id,operation,before_state,after_state,actor_user_id) values ('entity_profile',v_id,'DELETE',to_jsonb(old),null,private.current_user_id()); return old;
 elsif tg_op='INSERT' then v_id:=new.id; insert into public.qiraat_catalog_change_log(entity_kind,entity_id,operation,before_state,after_state,actor_user_id) values ('entity_profile',v_id,'INSERT',null,to_jsonb(new),private.current_user_id()); return new;
 else v_id:=new.id; insert into public.qiraat_catalog_change_log(entity_kind,entity_id,operation,before_state,after_state,actor_user_id) values ('entity_profile',v_id,'UPDATE',to_jsonb(old),to_jsonb(new),private.current_user_id()); return new;
 end if;
end; $function$;
revoke all on function private.audit_qiraat_entity_profile() from public,anon,authenticated,service_role;
create trigger qiraat_entity_profiles_audit after insert or update or delete on public.qiraat_entity_profiles for each row execute function private.audit_qiraat_entity_profile();
commit;

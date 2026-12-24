-- Phase 25: source traceability for scientific entity profiles
create table if not exists public.qiraat_profile_citations (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.qiraat_entity_profiles(id) on delete cascade,
  citation_id uuid not null references public.citations(id) on delete restrict,
  claim_key text not null check (claim_key in ('kunya','nisbah','alternate_names','era_label','death_year_hijri','death_year_ce','region','biography','scholarly_position','teachers_summary','students_summary','transmission_summary','methodological_notes')),
  claim_note text not null default '',
  review_status text not null default 'pending' check (review_status in ('pending','verified','rejected')),
  created_by uuid not null references public.users(id),
  reviewed_by uuid references public.users(id),
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  constraint qiraat_profile_citations_unique unique(profile_id,citation_id,claim_key),
  constraint qiraat_profile_citations_review_consistency check ((review_status='pending' and reviewed_by is null and reviewed_at is null) or (review_status in ('verified','rejected') and reviewed_by is not null and reviewed_at is not null))
);
alter table public.qiraat_profile_citations enable row level security;
revoke all on public.qiraat_profile_citations from anon, authenticated;
grant select, insert, delete on public.qiraat_profile_citations to authenticated;
create policy citations_read_for_qiraat_catalog_managers on public.citations for select to authenticated using ((select private.has_permission('qiraat.catalog.manage')));
create policy sources_read_for_qiraat_catalog_managers on public.sources for select to authenticated using ((select private.has_permission('qiraat.catalog.manage')));
create policy qiraat_profile_citations_read_authorized on public.qiraat_profile_citations for select to authenticated using ((select private.has_permission('qiraat.catalog.manage')) or (select private.has_permission('content.review')));
create policy qiraat_profile_citations_manager_insert on public.qiraat_profile_citations for insert to authenticated with check ((select private.has_permission('qiraat.catalog.manage')) and created_by=(select private.current_user_id()) and review_status='pending' and reviewed_by is null and reviewed_at is null and exists(select 1 from public.qiraat_entity_profiles p where p.id=profile_id and p.profile_status <> 'verified'));
create policy qiraat_profile_citations_manager_delete on public.qiraat_profile_citations for delete to authenticated using ((select private.has_permission('qiraat.catalog.manage')) and review_status='pending' and exists(select 1 from public.qiraat_entity_profiles p where p.id=profile_id and p.profile_status <> 'verified'));
create policy qiraat_profile_citations_reviewer_read_profiles on public.qiraat_entity_profiles for select to authenticated using ((select private.has_permission('content.review')));
create policy citations_read_for_scientific_review on public.citations for select to authenticated using ((select private.has_permission('content.review')));
create policy sources_read_for_scientific_review on public.sources for select to authenticated using ((select private.has_permission('content.review')));
create or replace function private.set_qiraat_profile_citation_actor() returns trigger language plpgsql security definer set search_path='' as $ begin if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if; new.created_by:=private.current_user_id(); new.review_status:='pending'; new.reviewed_by:=null; new.reviewed_at:=null; new.review_note:=null; return new; end; $;
revoke all on function private.set_qiraat_profile_citation_actor() from public,anon,authenticated;
create trigger qiraat_profile_citations_set_actor before insert on public.qiraat_profile_citations for each row execute function private.set_qiraat_profile_citation_actor();
create or replace function public.review_qiraat_profile_citation(p_link_id uuid,p_decision text,p_note text)
returns void language plpgsql security definer set search_path='' as $$
declare v_link public.qiraat_profile_citations%rowtype; v_source_status text; v_citation_status text; v_reviewer uuid;
begin
 if auth.uid() is null then raise exception 'Authentication required' using errcode='42501'; end if;
 if not private.has_permission('content.review') then raise exception 'Review permission required' using errcode='42501'; end if;
 if p_decision not in ('verified','rejected') then raise exception 'Invalid review decision' using errcode='22023'; end if;
 if nullif(btrim(p_note),'') is null then raise exception 'A review note is required' using errcode='22023'; end if;
 v_reviewer:=private.current_user_id();
 select * into v_link from public.qiraat_profile_citations where id=p_link_id for update;
 if not found then raise exception 'Evidence link not found' using errcode='P0002'; end if;
 if v_link.created_by=v_reviewer then raise exception 'Self-review is not allowed' using errcode='42501'; end if;
 if v_link.review_status <> 'pending' then raise exception 'Evidence link is already reviewed' using errcode='55000'; end if;
 if p_decision='verified' then
  select c.verification_status,s.verification_status into v_citation_status,v_source_status from public.citations c join public.sources s on s.id=c.source_id where c.id=v_link.citation_id;
  if v_citation_status is distinct from 'verified' or v_source_status is distinct from 'verified' then raise exception 'Citation and source must both be verified first' using errcode='55000'; end if;
 end if;
 update public.qiraat_profile_citations set review_status=p_decision,reviewed_by=v_reviewer,reviewed_at=now(),review_note=btrim(p_note) where id=p_link_id;
end; $$;
revoke all on function public.review_qiraat_profile_citation(uuid,text,text) from public,anon;
grant execute on function public.review_qiraat_profile_citation(uuid,text,text) to authenticated;

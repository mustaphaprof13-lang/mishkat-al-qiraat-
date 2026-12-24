-- Scientific source registry and citation locator fields.
alter table public.sources
 add column if not exists source_type text not null default 'book',
 add column if not exists language_code text not null default 'ar',
 add column if not exists isbn text,
 add column if not exists doi text,
 add column if not exists catalog_url text,
 add column if not exists verification_status text not null default 'unverified',
 add column if not exists verified_by uuid references public.users(id) on delete set null,
 add column if not exists verified_at timestamptz,
 add column if not exists bibliographic_notes text not null default '',
 add constraint sources_type_check check (source_type in ('book','manuscript','article','thesis','website','audio','other')),
 add constraint sources_verification_check check (verification_status in ('unverified','in_review','verified','rejected')),
 add constraint sources_year_check check (publication_year is null or publication_year between 1 and 3000);

alter table public.citations
 add column if not exists locator_type text not null default 'page',
 add column if not exists quotation_text text,
 add column if not exists verification_status text not null default 'unverified',
 add column if not exists verified_by uuid references public.users(id) on delete set null,
 add column if not exists verified_at timestamptz,
 add constraint citations_locator_check check (locator_type in ('page','folio','hadith_number','chapter','timestamp','url_fragment','other')),
 add constraint citations_verification_check check (verification_status in ('unverified','verified','rejected'));

insert into public.permissions(code,description) values ('content.source.manage','إدارة فهرس المصادر ومواضع الاستشهاد') on conflict(code) do nothing;
insert into public.role_permissions(role_id,permission_id)
select r.id,p.id from public.roles r cross join public.permissions p
where r.code='platform_admin' and p.code='content.source.manage' on conflict do nothing;

create or replace function private.has_permission(p_code text)
returns boolean language sql stable security definer set search_path=''
as $function$
 select exists (
  select 1 from public.users u join public.user_roles ur on ur.user_id=u.id
  join public.roles r on r.id=ur.role_id join public.role_permissions rp on rp.role_id=r.id
  join public.permissions p on p.id=rp.permission_id
  where u.auth_user_id=(select auth.uid()) and ur.revoked_at is null and ur.valid_from<=now()
   and (ur.valid_until is null or ur.valid_until>now())
   and r.code in ('platform_admin','qari_verifier','student_manager','scientific_reviewer','scientific_publisher')
   and p.code=p_code
 );
$function$;

drop policy if exists sources_read_for_approved_citations on public.sources;
create policy sources_read_for_approved_citations_or_managers on public.sources
for select to authenticated using (
 (select private.has_permission('content.source.manage'))
 or exists (select 1 from public.citations c join public.reading_rule_citations rrc on rrc.citation_id=c.id
 join public.reading_rules rr on rr.id=rrc.reading_rule_id
 where c.source_id=sources.id and rr.content_state='approved')
);
drop policy if exists citations_read_for_approved_rules on public.citations;
create policy citations_read_for_approved_rules_or_managers on public.citations
for select to authenticated using (
 (select private.has_permission('content.source.manage'))
 or exists (select 1 from public.reading_rule_citations rrc join public.reading_rules rr on rr.id=rrc.reading_rule_id
 where rrc.citation_id=citations.id and rr.content_state='approved')
);
grant select on public.sources,public.citations to authenticated;

create or replace function public.register_scientific_source(
 p_title text,p_author text,p_edition text,p_publisher text,p_publication_year integer,
 p_source_type text,p_language_code text,p_isbn text,p_doi text,p_catalog_url text,p_bibliographic_notes text
) returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_actor uuid; v_id uuid;
begin
 if not (select private.has_permission('content.source.manage')) then raise exception 'permission_denied' using errcode='42501'; end if;
 v_actor := (select private.current_user_id());
 if v_actor is null then raise exception 'account_profile_missing' using errcode='P0002'; end if;
 if p_title is null or length(btrim(p_title))<3 then raise exception 'source_title_required' using errcode='22023'; end if;
 if p_publication_year is not null and p_publication_year not between 1 and 3000 then raise exception 'invalid_publication_year' using errcode='22023'; end if;
 if p_catalog_url is not null and p_catalog_url !~ '^https?://' then raise exception 'invalid_catalog_url' using errcode='22023'; end if;
 insert into public.sources(title,author,edition,publisher,publication_year,source_type,language_code,isbn,doi,catalog_url,bibliographic_notes,rights_note,verification_status)
 values(btrim(p_title),nullif(btrim(p_author),''),nullif(btrim(p_edition),''),nullif(btrim(p_publisher),''),p_publication_year,coalesce(p_source_type,'book'),coalesce(p_language_code,'ar'),nullif(btrim(p_isbn),''),nullif(btrim(p_doi),''),nullif(btrim(p_catalog_url),''),coalesce(p_bibliographic_notes,''),'unverified','unverified')
 returning id into v_id;
 insert into public.audit_events(actor_user_id,action_code,target_type,target_id,outcome,metadata)
 values(v_actor,'source.register','source',v_id::text,'success',jsonb_build_object('title',btrim(p_title)));
 return v_id;
end;
$function$;

create or replace function public.register_scientific_citation(
 p_source_id uuid,p_volume text,p_page text,p_section text,p_locator_type text,
 p_quotation_text text,p_quotation_note text
) returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_actor uuid; v_id uuid;
begin
 if not (select private.has_permission('content.source.manage')) then raise exception 'permission_denied' using errcode='42501'; end if;
 v_actor := (select private.current_user_id());
 if v_actor is null then raise exception 'account_profile_missing' using errcode='P0002'; end if;
 if not exists(select 1 from public.sources where id=p_source_id) then raise exception 'source_not_found' using errcode='P0002'; end if;
 if coalesce(nullif(btrim(p_volume),''),nullif(btrim(p_page),''),nullif(btrim(p_section),'')) is null then raise exception 'citation_locator_required' using errcode='22023'; end if;
 insert into public.citations(source_id,volume,page,section,locator_type,quotation_text,quotation_note,verification_status)
 values(p_source_id,nullif(btrim(p_volume),''),nullif(btrim(p_page),''),nullif(btrim(p_section),''),coalesce(p_locator_type,'page'),nullif(btrim(p_quotation_text),''),nullif(btrim(p_quotation_note),''),'unverified')
 returning id into v_id;
 insert into public.audit_events(actor_user_id,action_code,target_type,target_id,outcome,metadata)
 values(v_actor,'citation.register','citation',v_id::text,'success',jsonb_build_object('source_id',p_source_id));
 return v_id;
end;
$function$;

revoke all on function public.register_scientific_source(text,text,text,text,integer,text,text,text,text,text,text) from public;
revoke all on function public.register_scientific_citation(uuid,text,text,text,text,text,text) from public;
grant execute on function public.register_scientific_source(text,text,text,text,integer,text,text,text,text,text,text) to authenticated;
grant execute on function public.register_scientific_citation(uuid,text,text,text,text,text,text) to authenticated;

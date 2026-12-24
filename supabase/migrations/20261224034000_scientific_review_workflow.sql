-- Scientific review workflow: separate review from publication.
-- No reviewer or publisher accounts are assigned by this migration.

insert into public.roles (code, title_ar, description)
values
 ('scientific_reviewer','مراجع علمي','مراجعة المحتوى القرائي وتسجيل القرارات العلمية ضمن التخصص'),
 ('scientific_publisher','مسؤول نشر علمي','نشر المادة بعد استيفاء مراجعتين مستقلتين')
on conflict (code) do nothing;

insert into public.permissions (code, description)
values
 ('content.review','تسجيل مراجعة علمية للمحتوى'),
 ('content.publish','نشر المحتوى بعد استيفاء شروط الاعتماد')
on conflict (code) do nothing;

insert into public.role_permissions (role_id, permission_id)
select r.id, p.id from public.roles r cross join public.permissions p
where (r.code='scientific_reviewer' and p.code='content.review')
   or (r.code='scientific_publisher' and p.code='content.publish')
   or (r.code='platform_admin' and p.code in ('content.review','content.publish'))
on conflict do nothing;

create unique index if not exists content_reviews_one_per_reviewer
on public.content_reviews(reading_rule_id, reviewer_user_id);

create or replace function private.has_permission(p_code text)
returns boolean language sql stable security definer set search_path=''
as $function$
 select exists (
  select 1 from public.users u
  join public.user_roles ur on ur.user_id=u.id
  join public.roles r on r.id=ur.role_id
  join public.role_permissions rp on rp.role_id=r.id
  join public.permissions p on p.id=rp.permission_id
  where u.auth_user_id=(select auth.uid())
   and ur.revoked_at is null and ur.valid_from<=now()
   and (ur.valid_until is null or ur.valid_until>now())
   and r.code in ('platform_admin','qari_verifier','student_manager','scientific_reviewer','scientific_publisher')
   and p.code=p_code
 );
$function$;

drop policy if exists rules_read_approved on public.reading_rules;
create policy rules_read_approved_or_reviewable on public.reading_rules
for select to authenticated using (
 content_state='approved'
 or (select private.has_permission('content.review'))
 or (select private.has_permission('content.publish'))
);

create policy content_reviews_read_authorized on public.content_reviews
for select to authenticated using (
 (select private.has_permission('content.review'))
 or (select private.has_permission('content.publish'))
);
create policy content_versions_read_authorized on public.content_versions
for select to authenticated using (
 (select private.has_permission('content.review'))
 or (select private.has_permission('content.publish'))
);
grant select on public.content_reviews, public.content_versions to authenticated;

create or replace function public.review_reading_rule(p_reading_rule_id uuid,p_decision public.review_decision,p_notes text)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_reviewer uuid; v_creator uuid;
begin
 if not (select private.has_permission('content.review')) then raise exception 'permission_denied' using errcode='42501'; end if;
 v_reviewer := (select private.current_user_id());
 if v_reviewer is null then raise exception 'account_profile_missing' using errcode='P0002'; end if;
 select created_by into v_creator from public.reading_rules
 where id=p_reading_rule_id and content_state in ('draft','under_review','needs_update');
 if not found then raise exception 'content_not_reviewable' using errcode='P0002'; end if;
 if v_creator=v_reviewer then raise exception 'author_cannot_review_own_content' using errcode='42501'; end if;
 if p_notes is null or length(btrim(p_notes))<10 then raise exception 'review_notes_required' using errcode='22023'; end if;
 insert into public.content_reviews(reading_rule_id,reviewer_user_id,decision,notes)
 values(p_reading_rule_id,v_reviewer,p_decision,btrim(p_notes))
 on conflict(reading_rule_id,reviewer_user_id)
 do update set decision=excluded.decision,notes=excluded.notes,reviewed_at=now();
 update public.reading_rules set content_state='under_review'
 where id=p_reading_rule_id and content_state in ('draft','needs_update');
end;
$function$;

create or replace function public.publish_reading_rule(p_reading_rule_id uuid)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_creator uuid; v_approvals integer;
begin
 if not (select private.has_permission('content.publish')) then raise exception 'permission_denied' using errcode='42501'; end if;
 select created_by into v_creator from public.reading_rules
 where id=p_reading_rule_id and content_state='under_review' for update;
 if not found then raise exception 'content_not_ready_for_publication' using errcode='P0002'; end if;
 select count(distinct reviewer_user_id) into v_approvals from public.content_reviews
 where reading_rule_id=p_reading_rule_id and decision='approve'
 and reviewer_user_id is distinct from v_creator;
 if v_approvals<2 then raise exception 'two_independent_approvals_required' using errcode='42501'; end if;
 if exists (select 1 from public.content_reviews where reading_rule_id=p_reading_rule_id
 and decision in ('reject','request_changes','hold')) then
  raise exception 'unresolved_review_decision' using errcode='42501';
 end if;
 update public.reading_rules set content_state='approved' where id=p_reading_rule_id;
end;
$function$;

revoke all on function public.review_reading_rule(uuid,public.review_decision,text) from public;
revoke all on function public.publish_reading_rule(uuid) from public;
grant execute on function public.review_reading_rule(uuid,public.review_decision,text) to authenticated;
grant execute on function public.publish_reading_rule(uuid) to authenticated;

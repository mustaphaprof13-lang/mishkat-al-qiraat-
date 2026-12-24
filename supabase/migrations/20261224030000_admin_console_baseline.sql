create schema if not exists private;
create or replace function private.has_permission(p_code text)
returns boolean language sql stable security definer set search_path = ''
as $$
 select exists (
  select 1 from public.users u
  join public.user_roles ur on ur.user_id=u.id
  join public.roles r on r.id=ur.role_id
  join public.role_permissions rp on rp.role_id=r.id
  join public.permissions p on p.id=rp.permission_id
  where u.auth_user_id=(select auth.uid())
   and ur.revoked_at is null and ur.valid_from<=now()
   and (ur.valid_until is null or ur.valid_until>now())
   and r.code in ('platform_admin','qari_verifier','student_manager')
   and p.code=p_code
 );
$$;
revoke all on function private.has_permission(text) from public,anon,authenticated;
grant usage on schema private to authenticated;
grant execute on function private.has_permission(text) to authenticated;
create or replace function public.admin_has_permission(permission_code text)
returns boolean language sql stable security invoker set search_path=''
as $$ select private.has_permission(permission_code); $$;
revoke all on function public.admin_has_permission(text) from public,anon;
grant execute on function public.admin_has_permission(text) to authenticated;

insert into public.roles(code,title_ar,description) values
('platform_admin','مدير المنصة','إدارة تشغيلية مركزية بصلاحيات مقيدة ومسجلة.'),
('qari_verifier','مراجع اعتماد المقرئين','التحقق من ملفات المقرئين ومؤهلاتهم.'),
('student_manager','مسؤول شؤون الطلاب','إدارة ربط الطلاب بالمقرئين.')
on conflict(code) do nothing;
insert into public.permissions(code,description) values
('admin.dashboard.read','عرض لوحة الإدارة ومؤشرات التشغيل.'),
('qari.verify','مراجعة مؤهلات المقرئين وتحديث حالة التحقق.'),
('students.assign','ربط الطلاب بالمقرئين المعتمدين وإدارة الإسناد.'),
('accounts.status.manage','تغيير حالة الحسابات.')
on conflict(code) do nothing;
insert into public.role_permissions(role_id,permission_id)
select r.id,p.id from public.roles r cross join public.permissions p
where (r.code='platform_admin' and p.code in ('admin.dashboard.read','qari.verify','students.assign','accounts.status.manage'))
or (r.code='qari_verifier' and p.code in ('admin.dashboard.read','qari.verify'))
or (r.code='student_manager' and p.code in ('admin.dashboard.read','students.assign'))
on conflict do nothing;

grant select on public.users,public.qari_profiles,public.qari_credentials,public.student_profiles,public.teacher_student_assignments to authenticated;
drop policy if exists admin_read_all_users on public.users;
create policy admin_read_all_users on public.users for select to authenticated using(private.has_permission('admin.dashboard.read'));
drop policy if exists admin_read_qari_profiles on public.qari_profiles;
create policy admin_read_qari_profiles on public.qari_profiles for select to authenticated using(private.has_permission('admin.dashboard.read'));
drop policy if exists admin_update_qari_profiles on public.qari_profiles;
create policy admin_update_qari_profiles on public.qari_profiles for update to authenticated using(private.has_permission('qari.verify')) with check(private.has_permission('qari.verify'));
drop policy if exists admin_read_qari_credentials on public.qari_credentials;
create policy admin_read_qari_credentials on public.qari_credentials for select to authenticated using(private.has_permission('admin.dashboard.read'));
drop policy if exists admin_update_qari_credentials on public.qari_credentials;
create policy admin_update_qari_credentials on public.qari_credentials for update to authenticated using(private.has_permission('qari.verify')) with check(private.has_permission('qari.verify'));
drop policy if exists admin_read_student_profiles on public.student_profiles;
create policy admin_read_student_profiles on public.student_profiles for select to authenticated using(private.has_permission('admin.dashboard.read'));
drop policy if exists admin_read_assignments on public.teacher_student_assignments;
create policy admin_read_assignments on public.teacher_student_assignments for select to authenticated using(private.has_permission('admin.dashboard.read'));
drop policy if exists admin_insert_assignments on public.teacher_student_assignments;
create policy admin_insert_assignments on public.teacher_student_assignments for insert to authenticated
with check(private.has_permission('students.assign')
 and exists(select 1 from public.qari_profiles qp where qp.user_id=teacher_user_id and qp.verification_status='verified')
 and exists(select 1 from public.student_profiles sp where sp.user_id=student_user_id));
drop policy if exists admin_update_assignments on public.teacher_student_assignments;
create policy admin_update_assignments on public.teacher_student_assignments for update to authenticated
using(private.has_permission('students.assign')) with check(private.has_permission('students.assign'));
grant update(verification_status,verified_at,verified_by) on public.qari_profiles to authenticated;
grant update(verification_status,verified_at,verified_by) on public.qari_credentials to authenticated;
grant insert(teacher_user_id,student_user_id,assigned_by,starts_at) on public.teacher_student_assignments to authenticated;
grant update(ends_at,revoked_at) on public.teacher_student_assignments to authenticated;
create index if not exists idx_user_roles_active_user_role on public.user_roles(user_id,role_id,valid_from,valid_until) where revoked_at is null;
create index if not exists idx_qari_credentials_status_created on public.qari_credentials(verification_status,created_at desc);
create index if not exists idx_assignments_active_teacher_student on public.teacher_student_assignments(teacher_user_id,student_user_id) where revoked_at is null;

drop policy if exists admin_read_all_users on public.users;
drop policy if exists admin_read_qari_profiles on public.qari_profiles;
drop policy if exists admin_read_qari_credentials on public.qari_credentials;
drop policy if exists admin_read_student_profiles on public.student_profiles;
drop policy if exists admin_read_assignments on public.teacher_student_assignments;
drop policy if exists users_read_self_and_assigned_qari on public.users;
create policy users_read_self_and_assigned_qari on public.users for select to authenticated
using(auth_user_id=(select auth.uid()) or private.has_permission('admin.dashboard.read')
or exists(select 1 from public.teacher_student_assignments a join public.qari_profiles qp on qp.user_id=a.teacher_user_id where a.student_user_id=users.id and a.teacher_user_id=(select private.current_user_id()) and a.revoked_at is null and (a.ends_at is null or a.ends_at>now()) and qp.verification_status='verified'));
drop policy if exists qari_profile_read_self on public.qari_profiles;
create policy qari_profile_read_self on public.qari_profiles for select to authenticated
using(exists(select 1 from public.users u where u.id=qari_profiles.user_id and u.auth_user_id=(select auth.uid())) or private.has_permission('admin.dashboard.read'));
drop policy if exists qari_credentials_read_self on public.qari_credentials;
create policy qari_credentials_read_self on public.qari_credentials for select to authenticated
using(exists(select 1 from public.users u where u.id=qari_credentials.qari_user_id and u.auth_user_id=(select auth.uid())) or private.has_permission('admin.dashboard.read'));
drop policy if exists student_profile_read_self on public.student_profiles;
create policy student_profile_read_self on public.student_profiles for select to authenticated
using(exists(select 1 from public.users u where u.id=student_profiles.user_id and u.auth_user_id=(select auth.uid())) or private.has_permission('admin.dashboard.read'));
drop policy if exists assignments_read_participants on public.teacher_student_assignments;
create policy assignments_read_participants on public.teacher_student_assignments for select to authenticated
using(exists(select 1 from public.users u where u.id=teacher_student_assignments.teacher_user_id and u.auth_user_id=(select auth.uid())) or exists(select 1 from public.users u where u.id=teacher_student_assignments.student_user_id and u.auth_user_id=(select auth.uid())) or private.has_permission('admin.dashboard.read'));

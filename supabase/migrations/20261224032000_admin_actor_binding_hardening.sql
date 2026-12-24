drop policy if exists admin_update_qari_profiles on public.qari_profiles;
create policy admin_update_qari_profiles on public.qari_profiles
for update to authenticated
using(private.has_permission('qari.verify'))
with check(
 private.has_permission('qari.verify')
 and verified_by=(select private.current_user_id())
 and verification_status in ('pending','verified','rejected')
);
drop policy if exists admin_update_qari_credentials on public.qari_credentials;
create policy admin_update_qari_credentials on public.qari_credentials
for update to authenticated
using(private.has_permission('qari.verify'))
with check(
 private.has_permission('qari.verify')
 and verified_by=(select private.current_user_id())
 and verification_status in ('pending','verified','rejected','needs_update')
);
drop policy if exists admin_insert_assignments on public.teacher_student_assignments;
create policy admin_insert_assignments on public.teacher_student_assignments
for insert to authenticated
with check(
 private.has_permission('students.assign')
 and assigned_by=(select private.current_user_id())
 and exists(select 1 from public.qari_profiles qp where qp.user_id=teacher_user_id and qp.verification_status='verified')
 and exists(select 1 from public.student_profiles sp where sp.user_id=student_user_id)
);
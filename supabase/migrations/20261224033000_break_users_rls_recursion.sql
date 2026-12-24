-- Break the users -> assignments -> users RLS recursion.
-- The SECURITY DEFINER helper performs a narrowly scoped ownership check
-- without recursively invoking the policies on the referenced tables.

create or replace function private.can_read_assigned_student(p_student_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.users as teacher
    join public.teacher_student_assignments as a
      on a.teacher_user_id = teacher.id
    join public.qari_profiles as qp
      on qp.user_id = teacher.id
    where teacher.auth_user_id = (select auth.uid())
      and a.student_user_id = p_student_user_id
      and a.revoked_at is null
      and (a.ends_at is null or a.ends_at > now())
      and qp.verification_status = 'verified'
  );
$function$;

revoke all on function private.can_read_assigned_student(uuid) from public;
grant usage on schema private to authenticated;
grant execute on function private.can_read_assigned_student(uuid) to authenticated;

drop policy if exists users_read_self_and_assigned_qari on public.users;
create policy users_read_self_and_assigned_qari
on public.users
for select
to authenticated
using (
  auth_user_id = (select auth.uid())
  or (select private.has_permission('admin.dashboard.read'))
  or (select private.can_read_assigned_student(id))
);

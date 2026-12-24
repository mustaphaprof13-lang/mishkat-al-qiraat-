-- Mishkat Al-Qiraat — Phase 16 verified qari workspace access
BEGIN;
CREATE OR REPLACE FUNCTION private.current_user_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT u.id FROM public.users AS u
  WHERE u.auth_user_id = (SELECT auth.uid())
  LIMIT 1;
$$;
REVOKE ALL ON FUNCTION private.current_user_id() FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;\nGRANT EXECUTE ON FUNCTION private.current_user_id() TO authenticated;

DROP POLICY IF EXISTS users_read_assigned_students_for_verified_qari ON public.users;
CREATE POLICY users_read_assigned_students_for_verified_qari
ON public.users FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.teacher_student_assignments AS a
    JOIN public.qari_profiles AS qp ON qp.user_id = a.teacher_user_id
    WHERE a.student_user_id = users.id
      AND a.teacher_user_id = (SELECT private.current_user_id())
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
      AND qp.verification_status = 'verified'
  )
);

DROP POLICY IF EXISTS recitation_sessions_insert_verified_assigned_teacher ON public.recitation_sessions;
CREATE POLICY recitation_sessions_insert_verified_assigned_teacher
ON public.recitation_sessions FOR INSERT TO authenticated
WITH CHECK (
  teacher_user_id = (SELECT private.current_user_id())
  AND EXISTS (
    SELECT 1 FROM public.qari_profiles AS qp
    WHERE qp.user_id = teacher_user_id AND qp.verification_status = 'verified'
  )
  AND EXISTS (
    SELECT 1 FROM public.teacher_student_assignments AS a
    WHERE a.teacher_user_id = teacher_user_id
      AND a.student_user_id = recitation_sessions.student_user_id
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
  )
);
COMMIT;

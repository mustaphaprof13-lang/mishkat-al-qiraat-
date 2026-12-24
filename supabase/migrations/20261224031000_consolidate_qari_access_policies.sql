-- Consolidate qari workspace policies to one SELECT and one INSERT policy per action.
BEGIN;
DROP POLICY IF EXISTS users_read_self ON public.users;
DROP POLICY IF EXISTS users_read_assigned_students_for_verified_qari ON public.users;
CREATE POLICY users_read_self_and_assigned_qari
ON public.users FOR SELECT TO authenticated
USING (
  auth_user_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.teacher_student_assignments AS a
    JOIN public.qari_profiles AS qp ON qp.user_id = a.teacher_user_id
    WHERE a.student_user_id = users.id
      AND a.teacher_user_id = (SELECT private.current_user_id())
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
      AND qp.verification_status = 'verified'
  )
);
DROP POLICY IF EXISTS recitation_sessions_insert_assigned_teacher ON public.recitation_sessions;
DROP POLICY IF EXISTS recitation_sessions_insert_verified_assigned_teacher ON public.recitation_sessions;
CREATE POLICY recitation_sessions_insert_authorized_participant
ON public.recitation_sessions FOR INSERT TO authenticated
WITH CHECK (
  (
    EXISTS (SELECT 1 FROM public.users AS student
      WHERE student.id = recitation_sessions.student_user_id
        AND student.auth_user_id = (SELECT auth.uid()))
    AND EXISTS (SELECT 1 FROM public.teacher_student_assignments AS a
      WHERE a.student_user_id = recitation_sessions.student_user_id
        AND a.teacher_user_id = recitation_sessions.teacher_user_id
        AND a.revoked_at IS NULL
        AND (a.ends_at IS NULL OR a.ends_at > now()))
  )
  OR
  (
    recitation_sessions.teacher_user_id = (SELECT private.current_user_id())
    AND EXISTS (SELECT 1 FROM public.qari_profiles AS qp
      WHERE qp.user_id = recitation_sessions.teacher_user_id
        AND qp.verification_status = 'verified')
    AND EXISTS (SELECT 1 FROM public.teacher_student_assignments AS a
      WHERE a.teacher_user_id = recitation_sessions.teacher_user_id
        AND a.student_user_id = recitation_sessions.student_user_id
        AND a.revoked_at IS NULL
        AND (a.ends_at IS NULL OR a.ends_at > now()))
  )
);
COMMIT;

-- Mishkat Al-Qiraat — Auth identity mapping and least-privilege RLS baseline
-- Applied to project jsiqcukwssuvrkvoaxpy.
-- New Auth users receive a private student profile. Role assignment remains administrative.
BEGIN;

ALTER TABLE public.users
  ADD COLUMN auth_user_id uuid UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  new_profile_id uuid;
  chosen_name text;
BEGIN
  chosen_name := COALESCE(
    NULLIF(BTRIM(NEW.raw_user_meta_data ->> 'display_name'), ''),
    NULLIF(split_part(COALESCE(NEW.email, NEW.phone, 'طالب'), '@', 1), ''),
    'طالب'
  );

  INSERT INTO public.users (auth_user_id, email, phone, display_name, status)
  VALUES (NEW.id, NEW.email, NEW.phone, chosen_name, 'active')
  ON CONFLICT (auth_user_id) DO UPDATE
    SET email = EXCLUDED.email,
        phone = EXCLUDED.phone
  RETURNING id INTO new_profile_id;

  INSERT INTO public.student_profiles (user_id)
  VALUES (new_profile_id)
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.handle_new_auth_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_auth_user_created_mishkat ON auth.users;
CREATE TRIGGER on_auth_user_created_mishkat
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION private.handle_new_auth_user();

GRANT SELECT ON public.users TO authenticated;
GRANT UPDATE (display_name) ON public.users TO authenticated;
GRANT SELECT ON public.student_profiles TO authenticated;
GRANT UPDATE (preferred_language) ON public.student_profiles TO authenticated;
GRANT SELECT ON public.qari_profiles, public.qari_credentials TO authenticated;
GRANT SELECT ON public.courses, public.lessons TO authenticated;
GRANT SELECT ON public.qiraat_imams, public.qiraat_narrators,
  public.transmission_paths, public.reading_rules, public.sources, public.citations TO authenticated;
GRANT SELECT, INSERT ON public.enrollments TO authenticated;
GRANT SELECT ON public.teacher_student_assignments TO authenticated;
GRANT SELECT ON public.majalis, public.majlis_attendance TO authenticated;
GRANT SELECT, INSERT ON public.recitation_sessions TO authenticated;
GRANT SELECT, INSERT ON public.audio_submissions TO authenticated;
GRANT SELECT, INSERT ON public.feedback TO authenticated;

CREATE POLICY users_read_self ON public.users
FOR SELECT TO authenticated
USING (auth_user_id = (SELECT auth.uid()));

CREATE POLICY users_update_display_name_self ON public.users
FOR UPDATE TO authenticated
USING (auth_user_id = (SELECT auth.uid()))
WITH CHECK (auth_user_id = (SELECT auth.uid()));

CREATE POLICY student_profile_read_self ON public.student_profiles
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = student_profiles.user_id
    AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY student_profile_update_self ON public.student_profiles
FOR UPDATE TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = student_profiles.user_id
    AND u.auth_user_id = (SELECT auth.uid())
))
WITH CHECK (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = student_profiles.user_id
    AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY qari_profile_read_self ON public.qari_profiles
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = qari_profiles.user_id
    AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY qari_credentials_read_self ON public.qari_credentials
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = qari_credentials.qari_user_id
    AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY courses_read_approved ON public.courses
FOR SELECT TO authenticated
USING (content_status = 'approved');

CREATE POLICY lessons_read_approved ON public.lessons
FOR SELECT TO authenticated
USING (
  content_status = 'approved'
  AND EXISTS (
    SELECT 1 FROM public.courses c
    WHERE c.id = lessons.course_id AND c.content_status = 'approved'
  )
);

CREATE POLICY imams_read_approved ON public.qiraat_imams
FOR SELECT TO authenticated
USING (content_state = 'approved');

CREATE POLICY narrators_read_approved ON public.qiraat_narrators
FOR SELECT TO authenticated
USING (
  content_state = 'approved'
  AND EXISTS (
    SELECT 1 FROM public.qiraat_imams i
    WHERE i.id = qiraat_narrators.imam_id AND i.content_state = 'approved'
  )
);

CREATE POLICY paths_read_approved ON public.transmission_paths
FOR SELECT TO authenticated
USING (
  content_state = 'approved'
  AND EXISTS (
    SELECT 1 FROM public.qiraat_narrators n
    JOIN public.qiraat_imams i ON i.id = n.imam_id
    WHERE n.id = transmission_paths.narrator_id
      AND n.content_state = 'approved' AND i.content_state = 'approved'
  )
);

CREATE POLICY rules_read_approved ON public.reading_rules
FOR SELECT TO authenticated
USING (content_state = 'approved');

CREATE POLICY citations_read_for_approved_rules ON public.citations
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.reading_rule_citations rrc
  JOIN public.reading_rules rr ON rr.id = rrc.reading_rule_id
  WHERE rrc.citation_id = citations.id AND rr.content_state = 'approved'
));

CREATE POLICY sources_read_for_approved_citations ON public.sources
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.citations c
  JOIN public.reading_rule_citations rrc ON rrc.citation_id = c.id
  JOIN public.reading_rules rr ON rr.id = rrc.reading_rule_id
  WHERE c.source_id = sources.id AND rr.content_state = 'approved'
));

CREATE POLICY enrollments_read_self ON public.enrollments
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = enrollments.student_user_id AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY enrollments_insert_self_approved_course ON public.enrollments
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.users u
    WHERE u.id = enrollments.student_user_id AND u.auth_user_id = (SELECT auth.uid())
  )
  AND EXISTS (
    SELECT 1 FROM public.courses c
    WHERE c.id = enrollments.course_id AND c.content_status = 'approved'
  )
);

CREATE POLICY assignments_read_participants ON public.teacher_student_assignments
FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = teacher_student_assignments.teacher_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
  OR
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = teacher_student_assignments.student_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
);

CREATE POLICY majalis_read_participants ON public.majalis
FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = majalis.teacher_user_id AND u.auth_user_id = (SELECT auth.uid()))
  OR EXISTS (
    SELECT 1 FROM public.majlis_attendance ma
    JOIN public.users u ON u.id = ma.student_user_id
    WHERE ma.majlis_id = majalis.id AND u.auth_user_id = (SELECT auth.uid())
  )
);

CREATE POLICY attendance_read_self ON public.majlis_attendance
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.users u
  WHERE u.id = majlis_attendance.student_user_id
    AND u.auth_user_id = (SELECT auth.uid())
));

CREATE POLICY recitation_sessions_read_participants ON public.recitation_sessions
FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = recitation_sessions.student_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
  OR EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = recitation_sessions.teacher_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
);

CREATE POLICY recitation_sessions_insert_assigned_teacher ON public.recitation_sessions
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = recitation_sessions.student_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
  AND EXISTS (
    SELECT 1 FROM public.teacher_student_assignments a
    WHERE a.student_user_id = recitation_sessions.student_user_id
      AND a.teacher_user_id = recitation_sessions.teacher_user_id
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
  )
);

CREATE POLICY audio_read_owner_or_assigned_teacher ON public.audio_submissions
FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = audio_submissions.student_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
  OR EXISTS (
    SELECT 1 FROM public.recitation_sessions rs
    JOIN public.teacher_student_assignments a
      ON a.student_user_id = rs.student_user_id
     AND a.teacher_user_id = rs.teacher_user_id
    JOIN public.users teacher_user ON teacher_user.id = a.teacher_user_id
    WHERE rs.id = audio_submissions.recitation_session_id
      AND teacher_user.auth_user_id = (SELECT auth.uid())
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
  )
);

CREATE POLICY audio_insert_owner_with_consent ON public.audio_submissions
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = audio_submissions.student_user_id
      AND u.auth_user_id = (SELECT auth.uid()))
  AND EXISTS (
    SELECT 1 FROM public.recitation_sessions rs
    WHERE rs.id = audio_submissions.recitation_session_id
      AND rs.student_user_id = audio_submissions.student_user_id
  )
  AND EXISTS (
    SELECT 1 FROM public.consents c
    WHERE c.id = audio_submissions.recording_consent_id
      AND c.user_id = audio_submissions.student_user_id
      AND c.purpose = 'audio_recording'
      AND c.status = 'granted'
      AND c.withdrawn_at IS NULL
  )
  AND audio_submissions.ai_training_consent_id IS NULL
);

CREATE POLICY feedback_read_participants ON public.feedback
FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = feedback.student_user_id AND u.auth_user_id = (SELECT auth.uid()))
  OR EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = feedback.teacher_user_id AND u.auth_user_id = (SELECT auth.uid()))
);

CREATE POLICY feedback_insert_assigned_teacher ON public.feedback
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (SELECT 1 FROM public.users u
    WHERE u.id = feedback.teacher_user_id AND u.auth_user_id = (SELECT auth.uid()))
  AND EXISTS (
    SELECT 1 FROM public.teacher_student_assignments a
    WHERE a.teacher_user_id = feedback.teacher_user_id
      AND a.student_user_id = feedback.student_user_id
      AND a.revoked_at IS NULL
      AND (a.ends_at IS NULL OR a.ends_at > now())
  )
  AND EXISTS (
    SELECT 1 FROM public.recitation_sessions rs
    WHERE rs.id = feedback.recitation_session_id
      AND rs.teacher_user_id = feedback.teacher_user_id
      AND rs.student_user_id = feedback.student_user_id
  )
);

COMMIT;

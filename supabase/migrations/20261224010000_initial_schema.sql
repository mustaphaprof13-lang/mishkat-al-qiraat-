-- Mishkat Al-Qiraat — initial PostgreSQL schema
-- Design migration only. Apply only after security review and environment setup.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TYPE account_status AS ENUM ('pending','active','suspended','closed');
CREATE TYPE content_status AS ENUM ('draft','under_review','approved','needs_update','on_hold','withdrawn');
CREATE TYPE review_decision AS ENUM ('approve','request_changes','reject','hold');
CREATE TYPE consent_status AS ENUM ('granted','withdrawn','expired');
CREATE TYPE session_status AS ENUM ('planned','completed','cancelled','no_show');
CREATE TYPE recording_status AS ENUM ('private','processing','available_to_assigned_teacher','deleted','retention_expired');

CREATE TABLE users (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 email text UNIQUE,
 phone text UNIQUE,
 display_name text NOT NULL,
 status account_status NOT NULL DEFAULT 'pending',
 email_verified_at timestamptz,
 phone_verified_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK (email IS NOT NULL OR phone IS NOT NULL)
);
CREATE TABLE roles (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 code text NOT NULL UNIQUE,
 title_ar text NOT NULL,
 description text NOT NULL DEFAULT ''
);
CREATE TABLE permissions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 code text NOT NULL UNIQUE,
 description text NOT NULL
);
CREATE TABLE role_permissions (
 role_id uuid NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
 permission_id uuid NOT NULL REFERENCES permissions(id) ON DELETE CASCADE,
 PRIMARY KEY(role_id,permission_id)
);
CREATE TABLE user_roles (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 role_id uuid NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
 granted_by uuid REFERENCES users(id) ON DELETE SET NULL,
 grant_basis text,
 valid_from timestamptz NOT NULL DEFAULT now(),
 valid_until timestamptz,
 revoked_at timestamptz,
 CHECK (valid_until IS NULL OR valid_until > valid_from)
);
CREATE INDEX user_roles_user_active_idx ON user_roles(user_id) WHERE revoked_at IS NULL;

CREATE TABLE student_profiles (
 user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 preferred_language text NOT NULL DEFAULT 'ar',
 learning_notes text,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE qari_profiles (
 user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 biography text,
 verification_status text NOT NULL DEFAULT 'pending'
   CHECK (verification_status IN ('pending','in_review','verified','rejected','suspended')),
 verified_at timestamptz,
 verified_by uuid REFERENCES users(id) ON DELETE SET NULL
);
CREATE TABLE qari_credentials (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 qari_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE CASCADE,
 credential_title text NOT NULL,
 issuer text,
 scope_description text NOT NULL,
 evidence_storage_key text,
 verification_status text NOT NULL DEFAULT 'pending'
   CHECK (verification_status IN ('pending','verified','rejected')),
 verified_by uuid REFERENCES users(id) ON DELETE SET NULL,
 verified_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE teacher_student_assignments (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 teacher_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE RESTRICT,
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE CASCADE,
 assigned_by uuid REFERENCES users(id) ON DELETE SET NULL,
 starts_at timestamptz NOT NULL DEFAULT now(),
 ends_at timestamptz,
 revoked_at timestamptz,
 CHECK (teacher_user_id <> student_user_id),
 CHECK (ends_at IS NULL OR ends_at > starts_at)
);

CREATE TABLE courses (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 title text NOT NULL,
 description text NOT NULL DEFAULT '',
 level_code text NOT NULL,
 content_status content_status NOT NULL DEFAULT 'draft',
 version integer NOT NULL DEFAULT 1 CHECK(version > 0),
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE lessons (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
 title text NOT NULL,
 sequence_no integer NOT NULL CHECK(sequence_no > 0),
 body_markdown text NOT NULL DEFAULT '',
 content_status content_status NOT NULL DEFAULT 'draft',
 version integer NOT NULL DEFAULT 1 CHECK(version > 0),
 UNIQUE(course_id,sequence_no)
);
CREATE TABLE enrollments (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE CASCADE,
 course_id uuid NOT NULL REFERENCES courses(id) ON DELETE RESTRICT,
 status text NOT NULL DEFAULT 'active' CHECK(status IN ('active','paused','completed','cancelled')),
 enrolled_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(student_user_id,course_id)
);
CREATE TABLE majalis (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 teacher_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE RESTRICT,
 title text NOT NULL,
 scheduled_at timestamptz NOT NULL,
 duration_minutes integer CHECK(duration_minutes BETWEEN 5 AND 600),
 mode text NOT NULL DEFAULT 'online' CHECK(mode IN ('online','in_person')),
 status session_status NOT NULL DEFAULT 'planned',
 private_join_reference text,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE majlis_attendance (
 majlis_id uuid NOT NULL REFERENCES majalis(id) ON DELETE CASCADE,
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE CASCADE,
 attendance_status text NOT NULL DEFAULT 'invited' CHECK(attendance_status IN ('invited','present','absent','excused')),
 PRIMARY KEY(majlis_id,student_user_id)
);

CREATE TABLE consents (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 purpose text NOT NULL CHECK(purpose IN ('audio_recording','audio_review','ai_training','public_profile','other')),
 policy_version text NOT NULL,
 status consent_status NOT NULL,
 granted_at timestamptz,
 withdrawn_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK ((status <> 'granted') OR granted_at IS NOT NULL)
);
CREATE TABLE recitation_sessions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE RESTRICT,
 teacher_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE RESTRICT,
 majlis_id uuid REFERENCES majalis(id) ON DELETE SET NULL,
 scope_description text NOT NULL,
 started_at timestamptz,
 completed_at timestamptz,
 status session_status NOT NULL DEFAULT 'planned'
);
CREATE TABLE audio_submissions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 recitation_session_id uuid NOT NULL REFERENCES recitation_sessions(id) ON DELETE CASCADE,
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE RESTRICT,
 storage_key text NOT NULL UNIQUE,
 media_type text NOT NULL,
 duration_seconds integer CHECK(duration_seconds > 0),
 recording_status recording_status NOT NULL DEFAULT 'private',
 recording_consent_id uuid NOT NULL REFERENCES consents(id) ON DELETE RESTRICT,
 ai_training_consent_id uuid REFERENCES consents(id) ON DELETE RESTRICT,
 retention_until timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK (ai_training_consent_id IS NULL OR ai_training_consent_id <> recording_consent_id)
);
CREATE TABLE feedback (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 audio_submission_id uuid REFERENCES audio_submissions(id) ON DELETE SET NULL,
 recitation_session_id uuid NOT NULL REFERENCES recitation_sessions(id) ON DELETE CASCADE,
 teacher_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE RESTRICT,
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE RESTRICT,
 note text NOT NULL,
 location_reference text,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE ijazah_records (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 student_user_id uuid NOT NULL REFERENCES student_profiles(user_id) ON DELETE RESTRICT,
 qari_user_id uuid NOT NULL REFERENCES qari_profiles(user_id) ON DELETE RESTRICT,
 scope_as_declared_by_qari text NOT NULL,
 issued_at date NOT NULL,
 statement_reference text NOT NULL,
 verification_reference text,
 recorded_by uuid REFERENCES users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);

-- Scholarly catalogue: records are not publishable unless explicitly approved.
CREATE TABLE qiraat_imams (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 name_ar text NOT NULL UNIQUE,
 name_latin text,
 content_state content_status NOT NULL DEFAULT 'draft'
);
CREATE TABLE qiraat_narrators (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 imam_id uuid NOT NULL REFERENCES qiraat_imams(id) ON DELETE RESTRICT,
 name_ar text NOT NULL,
 content_state content_status NOT NULL DEFAULT 'draft',
 UNIQUE(imam_id,name_ar)
);
CREATE TABLE transmission_paths (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 narrator_id uuid NOT NULL REFERENCES qiraat_narrators(id) ON DELETE RESTRICT,
 path_name text NOT NULL,
 content_state content_status NOT NULL DEFAULT 'draft'
);
CREATE TABLE sources (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 title text NOT NULL,
 author text,
 edition text,
 publisher text,
 publication_year integer,
 rights_note text NOT NULL DEFAULT 'unverified',
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE citations (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 source_id uuid NOT NULL REFERENCES sources(id) ON DELETE RESTRICT,
 volume text,
 page text,
 section text,
 quotation_note text,
 UNIQUE(source_id,volume,page,section)
);
CREATE TABLE reading_rules (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 title text NOT NULL,
 topic text NOT NULL,
 description text NOT NULL,
 scope_description text NOT NULL,
 content_state content_status NOT NULL DEFAULT 'draft',
 version integer NOT NULL DEFAULT 1 CHECK(version > 0),
 created_by uuid REFERENCES users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE reading_rule_paths (
 reading_rule_id uuid NOT NULL REFERENCES reading_rules(id) ON DELETE CASCADE,
 path_id uuid NOT NULL REFERENCES transmission_paths(id) ON DELETE RESTRICT,
 PRIMARY KEY(reading_rule_id,path_id)
);
CREATE TABLE reading_rule_citations (
 reading_rule_id uuid NOT NULL REFERENCES reading_rules(id) ON DELETE CASCADE,
 citation_id uuid NOT NULL REFERENCES citations(id) ON DELETE RESTRICT,
 PRIMARY KEY(reading_rule_id,citation_id)
);
CREATE TABLE content_reviews (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 reading_rule_id uuid NOT NULL REFERENCES reading_rules(id) ON DELETE CASCADE,
 reviewer_user_id uuid NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
 decision review_decision NOT NULL,
 notes text NOT NULL,
 reviewed_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE content_versions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 reading_rule_id uuid NOT NULL REFERENCES reading_rules(id) ON DELETE CASCADE,
 version integer NOT NULL CHECK(version > 0),
 snapshot jsonb NOT NULL,
 change_summary text NOT NULL,
 created_by uuid REFERENCES users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(reading_rule_id,version)
);
CREATE TABLE audit_events (
 id bigserial PRIMARY KEY,
 actor_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
 action_code text NOT NULL,
 target_type text NOT NULL,
 target_id text,
 outcome text NOT NULL,
 request_id text,
 metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX audit_events_created_idx ON audit_events(created_at DESC);
CREATE INDEX audio_student_created_idx ON audio_submissions(student_user_id,created_at DESC);
CREATE INDEX recitation_teacher_started_idx ON recitation_sessions(teacher_user_id,started_at DESC);
CREATE INDEX content_reviews_item_idx ON content_reviews(reading_rule_id,reviewed_at DESC);

-- Deliberately no public read policies or public storage buckets are defined here.
-- Production access control must be enforced by the API and verified database policies.
COMMIT;

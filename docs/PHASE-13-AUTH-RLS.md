# Phase 13 — Authentication and Row-Level Security

Applied to the dedicated Supabase project `jsiqcukwssuvrkvoaxpy`.

## Delivered
- Linked `public.users.auth_user_id` to `auth.users.id`.
- Added a private-schema signup trigger that provisions a private application user and student profile.
- Kept role assignment administrative; client metadata cannot assign privileged roles.
- Granted only narrow browser privileges.
- Added 25 row-level policies across private profiles, approved learning/catalogue material, enrollments, teacher-student relationships, majalis, recitation sessions, audio submissions, and feedback.
- Audio submission insertion requires a granted recording consent and explicitly rejects an AI-training consent reference.
- No client grants were added for role/permission administration, scientific review decisions, audit logs, or ijazah issuance.

## Important limitations
- This is a conservative first policy baseline, not a complete production authorization system.
- No client-facing policies yet exist for creating or managing consent records, qari onboarding, scientific review, content publication, audit events, or ijazah records.
- New signups are provisioned as student profiles. Promoting a user to qari, reviewer, or administrator must be done through a trusted administrative workflow, never through user-editable metadata.
- Email/phone authentication settings, email delivery, password policy, CAPTCHA/rate limits, and redirect URLs still need dashboard configuration.
- The trigger currently provisions permanent email/phone users; anonymous sign-ins are not part of this flow.
- Storage buckets and private audio object policies have not yet been created. Do not upload recordings until those policies are implemented and tested.
- Do not expose service-role or secret keys in the web app. Use only the publishable key client-side.

## Verification
- Migration recorded as `auth_rls_baseline`.
- 30 public tables retain RLS enabled.
- 25 public RLS policies are present.
- Signup trigger and auth mapping column are present.
- Supabase security/performance/health issue checks returned no warning findings at verification time.
- End-user signup and cross-user access tests remain to be run before public launch.

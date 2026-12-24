# Phase 14 — Browser Authentication Portal

## Delivered
- Replaced the explanatory account page with a Supabase Auth browser client.
- Added email/password signup, sign-in, sign-out, password-reset requests, and the password-recovery completion form.
- Signup metadata contains only a display name; it does not grant roles.
- The client uses the project's publishable key only. No service-role or secret key is present.
- The signup redirect points to the current account page. The project must allow the deployed GitHub Pages URL in Auth URL Configuration.

## Security boundaries
- New accounts remain students under the existing database trigger.
- No role escalation, teacher onboarding, consent mutation, audio upload, or privileged review operation is exposed.
- Passwords are sent directly to Supabase Auth over HTTPS and are not stored by this page.
- This static browser client is an initial authentication integration, not a complete production account lifecycle.

## Required dashboard configuration
1. Set the Auth Site URL to the deployed GitHub Pages origin.
2. Add the exact account page URL (and any preview URLs actually used) to the Redirect URLs allowlist.
3. Configure email confirmation and reliable SMTP delivery before public signup.
4. Set suitable password and abuse-protection controls.

## Verification status
- Confirmed the project is ACTIVE_HEALTHY and retrieved its API URL and active publishable key.
- Confirmed the application profile schema contains display_name and auth_user_id.
- Audited database grants and RLS policies: the public client has only the intended table privileges; no authenticated table-level UPDATE grant exists on users. No Storage buckets exist yet.
- Browser signup/sign-in and password recovery cannot be end-to-end tested without a real user email inbox and the deployed redirect allowlist. The GitHub Pages URL could not be independently fetched during this verification. Do not treat the portal as publicly launched until those checks pass.

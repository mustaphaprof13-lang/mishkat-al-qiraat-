# Backend boundary — phase 11

**Status:** API contract draft only. This directory does not contain a running server.

## Hosting boundary
GitHub Pages serves static files; it does not run PostgreSQL, private file storage,
or a trusted server-side API. The API and database must be hosted separately.

## Required decisions before deployment
1. Select a managed PostgreSQL/API provider and a region that meets privacy and legal requirements.
2. Configure authentication, email verification, account recovery, and MFA for privileged roles.
3. Apply the reviewed SQL migration in a non-production environment first.
4. Implement server-side role and relationship checks; never trust role names supplied by the browser.
5. Configure private object storage for audio, short-lived signed URLs, retention, and deletion.
6. Add rate limits, audit logging, backups, restore drills, monitoring, and incident response.
7. Configure secrets only in the provider's secret manager or deployment environment. Never commit them.

## API contract
See [openapi.yaml](./openapi.yaml). Its example server URL is intentionally invalid.
The contract is not evidence that endpoints exist or that requests can be served.

## Minimum access rules
- Students can read and manage only their own profile and learning records.
- A qari can access a student's audio only while an active, explicit assignment exists
  and the required consent is valid.
- Reviewers can review only content assigned to them and within their verified scope.
- Content editors cannot approve scholarly material.
- Technical administrators cannot grant themselves scholarly authority or browse audio
  by virtue of technical administration.
- Ijazah records are entered only after a qualified qari confirms the real-world process;
  no automated endpoint issues an ijazah.

## Security acceptance tests
Before production, automate at least these negative cases:
- Student A cannot read Student B's profile, enrollment, session, or audio.
- Unassigned qari cannot read a student's audio or submit feedback for that student.
- Expired or withdrawn consent blocks new audio upload and access where applicable.
- Content editor cannot approve a reading rule.
- System administrator cannot approve scholarly content or access private audio by default.
- A reviewer cannot approve content outside their assigned scope.
- Expired/revoked role grants are rejected immediately.

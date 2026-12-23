# Appsy CRM production progress

## Done
- Installed Flutter 3.38.5 stable SDK in `/opt/flutter`.
- Persisted Flutter installation instructions in `.devcontainer/devcontainer.json`.
- Reviewed the full `lib/` source surface and baseline build.
- Supabase schema/migrations and owner-only user-management Edge Function are present.
- Added pgTAP RLS test coverage for owner, manager and executive lead visibility and delete policy.
- Replaced demo/local login fallback with Supabase Auth email/password sign-in.
- Added `--dart-define` Supabase configuration and a configuration-required screen.
- Fixed all baseline analyzer notes.
- Phase 1 validation: `flutter analyze` has no issues; `flutter test` passes; `flutter build web` succeeds.
- Added Supabase-backed lead repository pagination and relationship mapping.
- Leads now have loading, error/retry and empty states.
- Phase 2 foundation validation: `flutter analyze` has no issues; `flutter test` passes; `flutter build web` succeeds.
- Added CSV parser and tests, GitHub Actions validation workflow, Android placeholder app ID/name, and setup/release/backup README.
- Added owner report date-range filtering for funnel, agent and source views.
- Phase 3/4 partial validation: `flutter analyze` has no issues; `flutter test` passes; `flutter build web` succeeds.

## Not done / untested
- Follow-up complete/reschedule UI, independent site-visit scheduling, reassignment/bulk history, booking/lost UI, CSV preview/export, and full reports conversions need additional implementation.
- Responsive/accessibility pass and main-screen tests are partial/not complete.
- One repository per data type/state approach and >400-line file splitting are only partially complete.
- The full UI still contains shared-preferences/local-store flows and name-based legacy assignment in places.
- Loading/empty/error/retry has not been applied consistently to every page.
- Supabase RLS tests require a running Supabase project/database and `supabase test db`; not executed locally.
- Remaining UI local stores and name-based assignment flows are not yet fully migrated.
- Architecture, sales features, release quality and CI work remain.
- Supabase credentials and deployment/first-owner creation require manual credentials and steps.

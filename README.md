# Appsy CRM

Flutter CRM for Indian real-estate sales teams.

## Local setup

1. Open this repository in the included dev container or install Flutter 3.38.5 stable.
2. Run `flutter pub get`.
3. Supply only the public Supabase values at run/build time:

   ```bash
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
   ```

Never commit `SUPABASE_URL`, publishable/anon keys are public app configuration, or any
`service_role` key. The service-role key belongs only in Supabase Edge Function secrets.

## Supabase

Apply `supabase/migrations/20261223080000_appsy_crm.sql` to the target project.
Deploy `supabase/functions/manage-users/index.ts` and configure its required Supabase
runtime secrets. The database test is a pgTAP RLS test:

```bash
supabase test db
```

## First owner

Create the first Auth user in Supabase Dashboard > Authentication. Create/verify its
`public.profiles` row manually with `role='owner'`, the target `company_id`, and an
active `true` value. The normal trigger may create the profile from Auth user metadata;
metadata must include `company_id`, `full_name`, and `role`. Owners can then invite
additional users through the owner management integration/Edge Function.

## Android release

The Android application ID is currently `com.appsy.crm.placeholder`; replace both the
placeholder application ID and namespace consistently before publishing.

Create a release keystore and keep it outside this repository:

```bash
keytool -genkey -v -keystore ~/appsy-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias appsy
```

Create `android/key.properties` locally (gitignored) with `storePassword`,
`keyPassword`, `keyAlias`, and `storeFile=/absolute/path/to/appsy-release.jks`, then
configure `android/app/build.gradle.kts` to load it and use `signingConfigs.release`.
Never commit the keystore or key properties.

## Web deployment

Build with the public Supabase dart defines:

```bash
flutter build web \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

Deploy `build/web` to a static host and configure SPA fallback routing.

## Backup

Use Supabase managed point-in-time recovery and scheduled database backups appropriate
for the plan. Before destructive migrations, export schema and data and test restores
in a staging project. Keep Auth and object-storage backups in the recovery plan too.

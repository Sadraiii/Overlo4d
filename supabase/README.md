# Account server

Optional accounts and encrypted sync run on Supabase. The app code is in the App Store build only and
stays hidden while `CloudConfig.server` is nil (`Sources/Overlo4d/Cloud/CloudConfig.swift`).

## Setting it up

1. Create a project at supabase.com in an EU region. The Free plan is enough to test. Free projects
   pause after a week without use.
2. SQL Editor: run `migrations/0001_sync.sql`.
3. Authentication > Emails > SMTP Settings: add a custom sender. Supabase's own sender only mails
   your team, 2 an hour, and new Free projects can't edit its templates. A Gmail address works:
   host `smtp.gmail.com`, port `465`, the address as user name, a Google app password as password.
4. Authentication > Emails > Templates: put `{{ .Token }}` in **Confirm signup** and
   **Reset password**. The app asks for the code and does not open email links.
5. Put the project URL and the publishable (anon) key in `CloudConfig.server`. Both are public.
   Never put the `secret` / `service_role` key or the database password in the repository.

## Before a release with it switched on

- `PRIVACY.md`: it says there is no account and no server. Say what is stored (email, user ID,
  encrypted records), where, and how to delete it.
- `Support/PrivacyInfo.xcprivacy` and App Store Connect's privacy answers: email address and user ID
  are collected and linked to the user.
- App Review needs a working demo account.
- Sync between two real phones has to be tried first.

## Sign in with Apple (off: `CloudConfig.offersSignInWithApple`)

Needs the Sign in with Apple capability on the app ID and entitlements, the Apple provider in
Supabase, and revoking the Apple token when an account is deleted, which is not written yet.

## Checking the database rules

`bash supabase/tests/run.sh` applies the migrations to a throwaway local Postgres. CI runs it too.

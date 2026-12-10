# Supabase setup

The browser login page uses Supabase Auth; the database migration creates a profile for each new Auth user and assigns the safe default role `user`.

## Configure

1. Create or select the FEMDESAL Supabase project and copy its **Project URL** and **publishable/anon key** into `js/supabase-config.js` (browser-facing publishable key only; never use a `secret` or `service_role` key in frontend code).
2. In the Supabase SQL Editor, run `migrations/20261210000000_profiles_and_roles.sql`.
3. Enable email/password authentication in Supabase Auth. For local development, add the local site URL to the allowed redirect URLs if using email confirmation.
4. Serve the repository through a local web server (not `file://`) to use the login page.

New users can sign up on `login.html`. A profile row is created by the database trigger, with role `user`. The profile table uses RLS; authenticated users can read their own profile, admins can read all profiles, and users cannot change their own role.

## Promote the first administrator

First create the intended admin account through `login.html` and confirm its email in Supabase Auth if confirmations are enabled. Then run this statement in the Supabase SQL Editor, replacing the address with the exact account email:

```sql
update public.profiles p
set role = 'admin', updated_at = now()
from auth.users u
where p.id = u.id and lower(u.email) = lower('admin@example.com');
```

Run this only as a trusted project owner. Never add an admin role selector to public signup; admin assignment is intentionally an owner-only SQL operation.

## Project access status

The connected Supabase integration reported creating a FEMDESAL project, but then denied access when asked to inspect it, and its project list remained empty. The schema and browser integration are prepared in this repository, but the migration has not been applied and real login is not active until the connected Supabase account can access the project. Check the Supabase account's project and organization permissions, then configure the URL and publishable key above.

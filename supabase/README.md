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

## Connected project

Project ref: `wsosnyznibucayfxufkk` (Singapore region). The profiles-and-roles migration has been applied and verified. The public project URL and publishable key are set in `js/supabase-config.js`; that key is intended for browser use and is protected by database RLS. Email/password signups are enabled with email confirmation required. Supabase Auth's site URL is configured as the deployed products page (`https://jpmagbanua565-prog.github.io/newfemdesal/products.html`), with the deployed site's callback paths plus local/preview development in the redirect allow-list.

After sign-in, administrators go to `admin.html`; customers go to `user.html`. Each destination checks the authenticated profile role and uses the profile RLS policies.

## Orders and fulfillment

The orders migration adds `orders` and `order_items`, with row-level security so a customer can only read their own orders while admins can read all orders. `products.html` submits delivery name, phone, address, and cart lines through the `place_order` RPC. The database validates catalog item names and prices and starts each order with `pending` status. In the admin dashboard, filter pending/preparing work or the ready-to-dispatch queue, inspect delivery details and line items, and move the status through preparing, ready, out for delivery, delivered, or cancelled. Customers can see their own order status in `user.html`.

The queue is empty until a signed-in customer submits an order from the products page. New orders are immediately stored against that user's profile; the admin queue refreshes automatically and the customer sees the same submitted order in both `user.html` and `SHOPPING_CART.html`.

No admin account has been promoted yet. Create and confirm the intended account first, then run the admin-promotion SQL above using that account's email. Do not promote an unknown or unverified address.

-- Order placement and admin fulfillment queue for FEMDESAL.
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete restrict,
  customer_name text not null,
  customer_email text not null,
  phone text not null,
  delivery_address text not null,
  status text not null default 'pending'
    check (status in ('pending', 'preparing', 'ready', 'out_for_delivery', 'delivered', 'cancelled')),
  total numeric(10,2) not null check (total >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id bigint generated always as identity primary key,
  order_id uuid not null references public.orders (id) on delete cascade,
  product_name text not null,
  unit_price numeric(10,2) not null check (unit_price >= 0),
  quantity integer not null check (quantity between 1 and 99),
  line_total numeric(10,2) generated always as (unit_price * quantity) stored
);

create index if not exists orders_user_created_idx on public.orders (user_id, created_at desc);
create index if not exists orders_status_created_idx on public.orders (status, created_at asc);
create index if not exists order_items_order_idx on public.order_items (order_id);

alter table public.orders enable row level security;
alter table public.order_items enable row level security;

grant select on public.orders, public.order_items to authenticated;
grant update (status) on public.orders to authenticated;

create policy "Customers read own orders and admins read all"
on public.orders for select to authenticated
using ((select auth.uid()) = user_id or (select public.is_admin()));

create policy "Admins update fulfillment status"
on public.orders for update to authenticated
using ((select public.is_admin()))
with check ((select public.is_admin()));

create policy "Customers read own order items and admins read all"
on public.order_items for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_id
      and (o.user_id = (select auth.uid()) or (select public.is_admin()))
  )
);

-- Trusted catalog prices are fixed on the server, not accepted from the browser.
create or replace function public.place_order(
  p_items jsonb,
  p_customer_name text,
  p_phone text,
  p_delivery_address text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_order_id uuid;
  v_total numeric(10,2) := 0;
  v_item jsonb;
  v_name text;
  v_price numeric(10,2);
  v_quantity integer;
  v_email text := auth.jwt() ->> 'email';
begin
  if v_user_id is null then raise exception 'Sign in before placing an order'; end if;
  if p_items is null or jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) < 1 or jsonb_array_length(p_items) > 12 then
    raise exception 'Add between 1 and 12 products to your order';
  end if;
  if nullif(trim(p_customer_name), '') is null or length(trim(p_customer_name)) > 120 then
    raise exception 'Enter a valid customer name';
  end if;
  if nullif(trim(p_phone), '') is null or length(trim(p_phone)) > 40 then
    raise exception 'Enter a valid phone number';
  end if;
  if nullif(trim(p_delivery_address), '') is null or length(trim(p_delivery_address)) > 500 then
    raise exception 'Enter a valid delivery address';
  end if;
  if nullif(trim(v_email), '') is null then raise exception 'Your account must have a confirmed email'; end if;

  for v_item in select value from jsonb_array_elements(p_items) loop
    v_name := v_item ->> 'name';
    begin
      v_quantity := (v_item ->> 'quantity')::integer;
    exception when others then
      raise exception 'Invalid product quantity';
    end;
    if v_quantity < 1 or v_quantity > 99 then raise exception 'Each quantity must be between 1 and 99'; end if;
    v_price := case v_name
      when 'Garlic de Sal' then 5
      when 'Butter de Sal' then 5
      when 'Creamy Pandesal' then 5
      when 'Ube Cheese Pandesal' then 6
      when 'Chocolate Pandesal' then 6
      when 'Manlunggay Pandesal' then 7
      else null
    end;
    if v_price is null then raise exception 'Unknown product in order'; end if;
    v_total := v_total + (v_price * v_quantity);
  end loop;

  insert into public.orders (user_id, customer_name, customer_email, phone, delivery_address, total)
  values (v_user_id, trim(p_customer_name), v_email, trim(p_phone), trim(p_delivery_address), v_total)
  returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items) loop
    v_name := v_item ->> 'name';
    v_quantity := (v_item ->> 'quantity')::integer;
    v_price := case v_name
      when 'Garlic de Sal' then 5
      when 'Butter de Sal' then 5
      when 'Creamy Pandesal' then 5
      when 'Ube Cheese Pandesal' then 6
      when 'Chocolate Pandesal' then 6
      when 'Manlunggay Pandesal' then 7
    end;
    insert into public.order_items (order_id, product_name, unit_price, quantity)
    values (v_order_id, v_name, v_price, v_quantity);
  end loop;
  return v_order_id;
end;
$$;

revoke all on function public.place_order(jsonb, text, text, text) from public, anon;
grant execute on function public.place_order(jsonb, text, text, text) to authenticated;

comment on table public.orders is 'Customer orders; only admins may change fulfillment status, customers can read only their own orders.';
comment on table public.order_items is 'Immutable order item snapshots with server-validated prices.';

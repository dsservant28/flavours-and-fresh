-- Flavours and Fresh: Row Level Security, grants, realtime, image storage
--
-- Who can do what:
--   anon (any shopper)    read active categories/products/options and store settings,
--                         call place_order() and get_order_status(). Nothing else.
--   authenticated, admin  everything below, through RLS.
--   authenticated, not in public.admins   same as anon (signups should be disabled anyway).

-- ---------------------------------------------------------------------------
-- Turn RLS on everywhere
-- ---------------------------------------------------------------------------
alter table public.admins          enable row level security;
alter table public.categories      enable row level security;
alter table public.products        enable row level security;
alter table public.product_options enable row level security;
alter table public.store_settings  enable row level security;
alter table public.orders          enable row level security;
alter table public.order_items     enable row level security;

-- ---------------------------------------------------------------------------
-- Table privileges. Supabase grants broad defaults to anon/authenticated;
-- reset them so the grants below are the whole story, and RLS is a second wall.
-- ---------------------------------------------------------------------------
revoke all on public.admins, public.categories, public.products, public.product_options,
              public.store_settings, public.orders, public.order_items
  from anon, authenticated;

grant select on public.categories, public.products, public.product_options, public.store_settings
  to anon, authenticated;

grant insert, update, delete on public.categories, public.products, public.product_options
  to authenticated;
grant update on public.store_settings to authenticated;

grant select on public.admins to authenticated;

-- Orders are only created by place_order(). Admins may change status, payment,
-- delivery time and fix customer details, but never prices or totals.
grant select on public.orders, public.order_items to authenticated;
grant update (status, payment_status, estimated_delivery_at,
              customer_name, phone, address, landmark, notes)
  on public.orders to authenticated;

-- ---------------------------------------------------------------------------
-- Function privileges (Postgres grants EXECUTE to PUBLIC by default)
-- ---------------------------------------------------------------------------
revoke execute on function public.place_order(text, text, text, public.payment_method, jsonb, text, text) from public;
revoke execute on function public.get_order_status(uuid) from public;
revoke execute on function public.is_admin() from public;
revoke execute on function public.tg_orders_status_change() from public;
revoke execute on function public.tg_set_updated_at() from public;

grant execute on function public.place_order(text, text, text, public.payment_method, jsonb, text, text) to anon, authenticated;
grant execute on function public.get_order_status(uuid) to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Policies
-- ---------------------------------------------------------------------------
-- admins: an admin can see the admin list; nobody edits it through the API
-- (add admins in the SQL editor, see README).
create policy admins_select on public.admins
  for select to authenticated
  using ((select public.is_admin()));

-- catalog: shoppers see active rows, admins see and manage everything
create policy categories_read on public.categories
  for select to anon, authenticated
  using (is_active or (select public.is_admin()));
create policy categories_admin_write on public.categories
  for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

create policy products_read on public.products
  for select to anon, authenticated
  using (is_active or (select public.is_admin()));
create policy products_admin_write on public.products
  for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

create policy product_options_read on public.product_options
  for select to anon, authenticated
  using (
    (is_active and exists (select 1 from public.products p where p.id = product_id and p.is_active))
    or (select public.is_admin())
  );
create policy product_options_admin_write on public.product_options
  for all to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

-- settings: public read (delivery time, charges, UPI id), admin update
create policy store_settings_read on public.store_settings
  for select to anon, authenticated
  using (true);
create policy store_settings_admin_update on public.store_settings
  for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

-- orders and items: admins only. Customers use get_order_status(token).
create policy orders_admin_select on public.orders
  for select to authenticated
  using ((select public.is_admin()));
create policy orders_admin_update on public.orders
  for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

create policy order_items_admin_select on public.order_items
  for select to authenticated
  using ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- Realtime: new orders pushed to the admin screen. Realtime applies the
-- SELECT policies above, so only admins receive order rows.
-- ---------------------------------------------------------------------------
alter publication supabase_realtime add table public.orders;

-- ---------------------------------------------------------------------------
-- Product photos: public bucket, only admins upload/replace/delete
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do nothing;

create policy product_images_admin_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'product-images' and (select public.is_admin()));
create policy product_images_admin_update on storage.objects
  for update to authenticated
  using (bucket_id = 'product-images' and (select public.is_admin()))
  with check (bucket_id = 'product-images' and (select public.is_admin()));
create policy product_images_admin_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'product-images' and (select public.is_admin()));

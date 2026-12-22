\set ON_ERROR_STOP on
create schema tests;
grant usage on schema tests to anon, authenticated;
create function tests.expect_error(q text, expected text) returns void language plpgsql as $$
declare ok boolean := false;
begin
  begin
    execute q;
  exception when others then
    if sqlerrm like expected then ok := true;
    else raise exception 'expected error "%" but got "%" for: %', expected, sqlerrm, q; end if;
  end;
  if not ok then raise exception 'expected error "%" but query succeeded: %', expected, q; end if;
end $$;
create function tests.check(cond boolean, label text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FAILED: %', label; end if;
  raise notice 'ok - %', label;
end $$;
grant execute on all functions in schema tests to anon, authenticated;

-- an admin user and an ordinary logged-in user
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@example.com'),
  ('00000000-0000-0000-0000-00000000000b', 'someone@example.com');
insert into public.admins (user_id) values ('00000000-0000-0000-0000-00000000000a');

-- one inactive product to prove shoppers cannot see it
insert into public.products (name, sell_unit, stock_qty, is_active) values ('Hidden item', 'piece', 5, false);
insert into public.product_options (product_id, label, base_qty, price_paise)
  select id, '1 piece', 1, 100 from public.products where name = 'Hidden item';

create temp table t (k text primary key, v text);
grant all on t to anon, authenticated;
insert into t select 'hidden_opt', po.id::text from public.product_options po join public.products p on p.id = po.product_id where p.name = 'Hidden item';

-- ============ shopper (anon) ============
set role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', false);

select tests.check((select count(*) from public.products) = 16, 'anon sees 16 active products');
select tests.check(not exists (select 1 from public.products where name = 'Hidden item'), 'anon cannot see inactive product');
select tests.check(not exists (select 1 from public.product_options where label = '1 piece' and price_paise = 100), 'anon cannot see options of inactive product');
select tests.check((select delivery_eta_minutes from public.store_settings) = 45, 'anon can read store settings');
select tests.expect_error('select * from public.orders', 'permission denied%');
select tests.expect_error('select * from public.order_items', 'permission denied%');
select tests.expect_error('select * from public.admins', 'permission denied%');
select tests.expect_error($q$insert into public.orders (customer_name, phone, address, payment_method, subtotal_paise, delivery_charge_paise, total_paise, estimated_delivery_at) values ('x','9876543210','some address','cod',1,0,1,now())$q$, 'permission denied%');
select tests.expect_error($q$update public.product_options set price_paise = 1$q$, 'permission denied%');
select tests.expect_error($q$update public.store_settings set min_order_paise = 0$q$, 'permission denied%');
select tests.expect_error($q$insert into storage.objects (bucket_id, name) values ('product-images', 'x.jpg')$q$, '%row-level security%');

-- Place an order. The browser sends a "price" field: it must be ignored.
-- 2 x Apple 1 kg (175.00) + 1 x Kaju Katli 250 g (250.00) + 1 x Apple 500 g (90.00) = 690.00, free delivery (>= 500)
insert into t
select 'order1', to_jsonb(r) from public.place_order(
  '  Asha  ', '+91 98765 43210', '12 MG Road, Near Temple', 'cod',
  jsonb_build_array(
    jsonb_build_object('option_id', (select id from public.product_options where label='1 kg'  and product_id=(select id from public.products where name='Apple (Shimla)')), 'quantity', 2, 'price_paise', 1),
    jsonb_build_object('option_id', (select id from public.product_options where label='250 g' and product_id=(select id from public.products where name='Kaju Katli')),     'quantity', 1),
    jsonb_build_object('option_id', (select id from public.product_options where label='500 g' and product_id=(select id from public.products where name='Apple (Shimla)')), 'quantity', 1)
  ), 'Blue gate', 'Ring the bell') r;

select tests.check((select (v::jsonb->>'subtotal_paise')::int from t where k='order1') = 69000, 'subtotal computed in DB (690.00), browser price ignored');
select tests.check((select (v::jsonb->>'delivery_charge_paise')::int from t where k='order1') = 0, 'free delivery above 500');
select tests.check((select (v::jsonb->>'total_paise')::int from t where k='order1') = 69000, 'total 690.00');
select tests.check((select (v::jsonb->>'order_number')::int from t where k='order1') = 1001, 'order number starts at 1001');
select tests.check((select stock_qty from public.products where name='Apple (Shimla)') = 20000 - 2500, 'apple stock reduced by 2.5 kg');
select tests.check((select stock_qty from public.products where name='Kaju Katli') = 5000 - 250, 'kaju katli stock reduced by 250 g');

-- status page by token, no personal data
insert into t select 'status1', public.get_order_status((select (v::jsonb->>'public_token')::uuid from t where k='order1'));
select tests.check((select v::jsonb->>'status' from t where k='status1') = 'new', 'status page shows status');
select tests.check((select jsonb_array_length(v::jsonb->'items') from t where k='status1') = 3, 'status page shows 3 items');
select tests.check((select not (v::jsonb ? 'phone') and not (v::jsonb ? 'address') and not (v::jsonb ? 'customer_name') from t where k='status1'), 'status page has no phone/address/name');
select tests.check(public.get_order_status(gen_random_uuid()) is null, 'random token finds nothing');

-- small order pays delivery: 1 x Tomato 1kg (38.00) + 2 x Banana 6 pcs (96.00) = 134.00 + 30 = 164.00
insert into t
select 'order2', to_jsonb(r) from public.place_order('Ravi', '9123456789', 'Flat 4, Lake View', 'upi',
  jsonb_build_array(
    jsonb_build_object('option_id', (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Tomato' and po.label='1 kg'), 'quantity', 1),
    jsonb_build_object('option_id', (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Banana (Robusta)' and po.label='6 pieces'), 'quantity', 1),
    jsonb_build_object('option_id', (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Banana (Robusta)' and po.label='6 pieces'), 'quantity', 1)
  )) r;
select tests.check((select (v::jsonb->>'total_paise')::int from t where k='order2') = 16400, 'duplicate lines merged, delivery charge added (164.00)');
select tests.check((select stock_qty from public.products where name='Banana (Robusta)') = 108, 'banana stock 120 -> 108');

-- rejections
select tests.expect_error($q$select public.place_order('A', '12345', 'Some address', 'cod', '[{"option_id":1,"quantity":1}]')$q$, 'INVALID_PHONE');
select tests.expect_error($q$select public.place_order('', '9876500000', 'Some address', 'cod', '[{"option_id":1,"quantity":1}]')$q$, 'INVALID_NAME');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'abc', 'cod', '[{"option_id":1,"quantity":1}]')$q$, 'INVALID_ADDRESS');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[]')$q$, 'EMPTY_CART');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":1,"quantity":0}]')$q$, 'INVALID_ITEM');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":1,"quantity":2.5}]')$q$, 'INVALID_ITEM');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":"1","quantity":1}]')$q$, 'INVALID_ITEM');
select tests.expect_error($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":999999,"quantity":1}]')$q$, 'ITEM_UNAVAILABLE');
select tests.expect_error(format($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":%s,"quantity":1}]')$q$,
  (select v from t where k = 'hidden_opt')), 'ITEM_UNAVAILABLE');  -- option of an inactive product
-- 1 x Coriander (10.00) is below the 100.00 minimum
select tests.expect_error(format($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":%s,"quantity":1}]')$q$,
  (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Coriander leaves')), 'BELOW_MINIMUM');
-- 16 papayas, only 15 in stock
select tests.expect_error(format($q$select public.place_order('A', '9876500000', 'Some address', 'cod', '[{"option_id":%s,"quantity":16}]')$q$,
  (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Papaya')), 'OUT_OF_STOCK');
select tests.check((select stock_qty from public.products where name='Papaya') = 15, 'failed order left stock untouched');

-- flood protection: 3 orders per phone per 10 min
select public.place_order('Asha', '9876543210', '12 MG Road, Near Temple', 'cod',
  jsonb_build_array(jsonb_build_object('option_id', (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Peanut Chikki'), 'quantity', 3)));
select public.place_order('Asha', '9876543210', '12 MG Road, Near Temple', 'cod',
  jsonb_build_array(jsonb_build_object('option_id', (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Peanut Chikki'), 'quantity', 3)));
select tests.expect_error(format($q$select public.place_order('Asha', '9876543210', '12 MG Road', 'cod', '[{"option_id":%s,"quantity":3}]')$q$,
  (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Peanut Chikki')), 'TOO_MANY_ORDERS');

-- ============ logged in, not an admin ============
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-00000000000b"}', false);
select tests.check((select count(*) from public.orders) = 0, 'non-admin user sees no orders');
select tests.check((select count(*) from public.admins) = 0, 'non-admin user sees no admins');
select tests.check(not exists (select 1 from public.products where name = 'Hidden item'), 'non-admin cannot see inactive product');
update public.product_options set price_paise = 1;
select tests.check(not exists (select 1 from public.product_options where price_paise = 1), 'non-admin price update changes nothing');
select tests.expect_error($q$insert into public.products (name, sell_unit) values ('x','piece')$q$, '%row-level security%');

-- ============ admin ============
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"00000000-0000-0000-0000-00000000000a"}', false);
select tests.check((select count(*) from public.orders) = 4, 'admin sees all 4 orders');
select tests.check((select phone from public.orders where order_number = 1001) = '9876543210', 'phone normalised from +91 98765 43210');
select tests.check((select customer_name from public.orders where order_number = 1001) = 'Asha', 'name trimmed');
select tests.check(exists (select 1 from public.products where name = 'Hidden item'), 'admin sees inactive product');
update public.product_options set price_paise = 18000 where label = '1 kg' and product_id = (select id from public.products where name='Apple (Shimla)');
select tests.check((select unit_price_paise from public.order_items where product_name='Apple (Shimla)' and option_label='1 kg') = 17500, 'price change does not alter past order');
update public.store_settings set delivery_eta_minutes = 60, is_accepting_orders = true;
select tests.expect_error($q$update public.orders set total_paise = 1 where order_number = 1001$q$, 'permission denied%');
update public.orders set status = 'accepted', estimated_delivery_at = now() + interval '30 minutes' where order_number = 1001;
select tests.check((select status from public.orders where order_number = 1001) = 'accepted', 'admin can accept order');
update public.orders set status = 'cancelled' where order_number = 1001;
select tests.check((select stock_qty from public.products where name='Apple (Shimla)') = 20000, 'cancel restores apple stock');
select tests.check((select stock_qty from public.products where name='Kaju Katli') = 5000, 'cancel restores kaju katli stock');
select tests.expect_error($q$update public.orders set status = 'new' where order_number = 1001$q$, 'ORDER_CANCELLED');
insert into storage.objects (bucket_id, name) values ('product-images', 'apple.jpg');
select tests.check(true, 'admin can upload product image');
update public.store_settings set is_accepting_orders = false;

-- ============ store closed ============
reset role;
set role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', false);
select tests.expect_error(format($q$select public.place_order('B', '9000000001', 'Some address', 'cod', '[{"option_id":%s,"quantity":5}]')$q$,
  (select po.id from public.product_options po join public.products p on p.id=po.product_id where p.name='Peanut Chikki')), 'STORE_CLOSED');

reset role;
select tests.check((select count(*) from pg_publication_tables where pubname='supabase_realtime' and tablename='orders') = 1, 'orders table is in realtime publication');


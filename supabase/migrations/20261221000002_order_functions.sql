-- Flavours and Fresh: order placement and status
--
-- The browser never sends prices. It sends option ids and quantities only;
-- place_order() looks up prices, checks stock and settings, computes the totals,
-- writes the order and decrements stock, all in one transaction.
--
-- Errors are raised with a short machine code as the message (STORE_CLOSED,
-- INVALID_PHONE, ...) and a human sentence in DETAIL, so the frontend can map
-- them to friendly text. See README.md for the full list.

create or replace function public.place_order(
  p_customer_name  text,
  p_phone          text,
  p_address        text,
  p_payment_method public.payment_method,
  p_items          jsonb,
  p_landmark       text default null,
  p_notes          text default null
)
returns table (
  public_token          uuid,
  order_number          bigint,
  subtotal_paise        int,
  delivery_charge_paise int,
  total_paise           int,
  estimated_delivery_at timestamptz
)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  s            public.store_settings;
  v_phone      text;
  v_name       text := nullif(trim(p_customer_name), '');
  v_address    text := nullif(trim(p_address), '');
  v_landmark   text := nullif(trim(p_landmark), '');
  v_notes      text := nullif(trim(p_notes), '');
  v_elem       jsonb;
  v_opt_ids    bigint[] := '{}';
  v_qtys       int[]    := '{}';
  v_idx        int;
  v_found      int;
  v_bad        text;
  v_subtotal   bigint;
  v_delivery   int;
  v_order_id   uuid;
  v_token      uuid;
  v_number     bigint;
  v_eta        timestamptz;
begin
  select * into s from public.store_settings where id = 1;

  if not s.is_accepting_orders then
    raise exception 'STORE_CLOSED' using detail = s.closed_message;
  end if;

  -- ---- customer details ----------------------------------------------------
  if v_name is null or length(v_name) > 100 then
    raise exception 'INVALID_NAME' using detail = 'Please enter your name.';
  end if;

  -- accept "+91 98765 43210", "098765-43210", "9876543210"
  v_phone := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  if length(v_phone) = 12 and left(v_phone, 2) = '91' then
    v_phone := substr(v_phone, 3);
  elsif length(v_phone) = 11 and left(v_phone, 1) = '0' then
    v_phone := substr(v_phone, 2);
  end if;
  if v_phone !~ '^[6-9][0-9]{9}$' then
    raise exception 'INVALID_PHONE' using detail = 'Please enter a valid 10-digit mobile number.';
  end if;

  if v_address is null or length(v_address) < 5 or length(v_address) > 500 then
    raise exception 'INVALID_ADDRESS' using detail = 'Please enter your full delivery address.';
  end if;
  if length(v_landmark) > 200 or length(v_notes) > 500 then
    raise exception 'TEXT_TOO_LONG' using detail = 'Landmark or notes are too long.';
  end if;

  if p_payment_method is null then
    raise exception 'INVALID_PAYMENT' using detail = 'Please choose a payment method.';
  end if;

  -- ---- basic flood protection ----------------------------------------------
  if (select count(*) from public.orders o
       where o.phone = v_phone
         and o.created_at > now() - interval '10 minutes'
         and o.status <> 'cancelled') >= s.max_orders_per_phone_10min then
    raise exception 'TOO_MANY_ORDERS' using detail = 'You have placed several orders just now. Please call the store if you need help.';
  end if;

  -- ---- parse cart: [{"option_id": 12, "quantity": 2}, ...] -----------------
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'EMPTY_CART' using detail = 'Your cart is empty.';
  end if;
  if jsonb_array_length(p_items) > s.max_lines_per_order then
    raise exception 'CART_TOO_LARGE' using detail = 'Too many different items in one order.';
  end if;

  for v_elem in select value from jsonb_array_elements(p_items) loop
    if jsonb_typeof(v_elem) <> 'object'
       or jsonb_typeof(v_elem -> 'option_id') <> 'number'
       or jsonb_typeof(v_elem -> 'quantity') <> 'number'
       or (v_elem ->> 'option_id') !~ '^[0-9]{1,18}$'
       or (v_elem ->> 'quantity') !~ '^[0-9]{1,3}$'
       or (v_elem ->> 'quantity')::int not between 1 and 50 then
      raise exception 'INVALID_ITEM' using detail = 'One of the items in your cart is not valid. Please refresh and try again.';
    end if;

    -- merge duplicate lines for the same option
    v_idx := array_position(v_opt_ids, (v_elem ->> 'option_id')::bigint);
    if v_idx is null then
      v_opt_ids := v_opt_ids || (v_elem ->> 'option_id')::bigint;
      v_qtys    := v_qtys    || (v_elem ->> 'quantity')::int;
    else
      v_qtys[v_idx] := v_qtys[v_idx] + (v_elem ->> 'quantity')::int;
      if v_qtys[v_idx] > 50 then
        raise exception 'INVALID_ITEM' using detail = 'Maximum 50 of one item per order.';
      end if;
    end if;
  end loop;

  -- ---- lock the products involved (in id order, avoids deadlocks) ---------
  perform 1
    from public.products p
   where p.id in (select po.product_id from public.product_options po where po.id = any (v_opt_ids))
   order by p.id
     for update;

  -- every option must exist and be sellable
  select count(*) into v_found
    from public.product_options po
    join public.products p on p.id = po.product_id
    left join public.categories c on c.id = p.category_id
   where po.id = any (v_opt_ids)
     and po.is_active and p.is_active and coalesce(c.is_active, true);

  if v_found <> cardinality(v_opt_ids) then
    raise exception 'ITEM_UNAVAILABLE' using detail = 'Some items in your cart are no longer available. Please refresh your cart.';
  end if;

  -- stock check per product (several options can draw on one product's stock)
  select string_agg(x.name, ', ' order by x.name) into v_bad
    from (
      select p.name, p.stock_qty, sum(po.base_qty * r.qty) as needed
        from unnest(v_opt_ids, v_qtys) as r(option_id, qty)
        join public.product_options po on po.id = r.option_id
        join public.products p on p.id = po.product_id
       where p.stock_qty is not null
       group by p.id, p.name, p.stock_qty
    ) x
   where x.needed > x.stock_qty;

  if v_bad is not null then
    raise exception 'OUT_OF_STOCK' using detail = 'Not enough stock for: ' || v_bad || '. Please reduce the quantity.';
  end if;

  -- ---- totals ---------------------------------------------------------------
  select sum(po.price_paise::bigint * r.qty) into v_subtotal
    from unnest(v_opt_ids, v_qtys) as r(option_id, qty)
    join public.product_options po on po.id = r.option_id;

  if v_subtotal > 10000000 then  -- ₹1,00,000 sanity cap
    raise exception 'CART_TOO_LARGE' using detail = 'This order is too large to place online. Please call the store.';
  end if;

  if v_subtotal < s.min_order_paise then
    raise exception 'BELOW_MINIMUM'
      using detail = format('Minimum order is ₹%s.', to_char(s.min_order_paise / 100.0, 'FM999999990.00'));
  end if;

  v_delivery := case
    when s.free_delivery_min_paise is not null and v_subtotal >= s.free_delivery_min_paise then 0
    else s.delivery_charge_paise
  end;

  v_eta := now() + make_interval(mins => s.delivery_eta_minutes);

  -- ---- write ----------------------------------------------------------------
  insert into public.orders as o (
    customer_name, phone, address, landmark, notes, payment_method,
    subtotal_paise, delivery_charge_paise, total_paise, estimated_delivery_at
  ) values (
    v_name, v_phone, v_address, v_landmark, v_notes, p_payment_method,
    v_subtotal, v_delivery, v_subtotal + v_delivery, v_eta
  )
  returning o.id, o.public_token, o.order_number into v_order_id, v_token, v_number;

  insert into public.order_items (
    order_id, product_id, option_id, product_name, option_label, sell_unit,
    base_qty, unit_price_paise, quantity, line_total_paise
  )
  select v_order_id, p.id, po.id, p.name, po.label, p.sell_unit,
         po.base_qty, po.price_paise, r.qty, po.price_paise * r.qty
    from unnest(v_opt_ids, v_qtys) with ordinality as r(option_id, qty, ord)
    join public.product_options po on po.id = r.option_id
    join public.products p on p.id = po.product_id
   order by r.ord;

  update public.products p
     set stock_qty = p.stock_qty - u.used
    from (
      select po.product_id, sum(po.base_qty * r.qty) as used
        from unnest(v_opt_ids, v_qtys) as r(option_id, qty)
        join public.product_options po on po.id = r.option_id
       group by po.product_id
    ) u
   where p.id = u.product_id
     and p.stock_qty is not null;

  return query select v_token, v_number, v_subtotal::int, v_delivery, (v_subtotal + v_delivery)::int, v_eta;
end;
$$;

-- ---------------------------------------------------------------------------
-- Customer order status page: look up by the unguessable token only.
-- Returns no phone number or address.
-- ---------------------------------------------------------------------------
create or replace function public.get_order_status(p_token uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'order_number',          o.order_number,
    'status',                o.status,
    'payment_method',        o.payment_method,
    'payment_status',        o.payment_status,
    'subtotal_paise',        o.subtotal_paise,
    'delivery_charge_paise', o.delivery_charge_paise,
    'total_paise',           o.total_paise,
    'estimated_delivery_at', o.estimated_delivery_at,
    'created_at',            o.created_at,
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object(
               'product_name',     i.product_name,
               'option_label',     i.option_label,
               'quantity',         i.quantity,
               'unit_price_paise', i.unit_price_paise,
               'line_total_paise', i.line_total_paise
             ) order by i.id), '[]'::jsonb)
        from public.order_items i
       where i.order_id = o.id
    )
  )
  from public.orders o
  where o.public_token = p_token;
$$;

-- ---------------------------------------------------------------------------
-- Status changes made by admins
--  * stamps status_changed_at
--  * cancelling puts the stock back
--  * a cancelled order cannot be reopened (its stock has already been returned)
-- ---------------------------------------------------------------------------
create or replace function public.tg_orders_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    if old.status = 'cancelled' then
      raise exception 'ORDER_CANCELLED' using detail = 'A cancelled order cannot be reopened. Ask the customer to order again.';
    end if;

    new.status_changed_at := now();

    if new.status = 'cancelled' then
      update public.products p
         set stock_qty = p.stock_qty + r.qty
        from (
          select i.product_id, sum(i.base_qty * i.quantity) as qty
            from public.order_items i
           where i.order_id = new.id and i.product_id is not null
           group by i.product_id
        ) r
       where p.id = r.product_id
         and p.stock_qty is not null;
    end if;
  end if;
  return new;
end;
$$;

create trigger orders_status_change before update of status on public.orders
  for each row execute function public.tg_orders_status_change();

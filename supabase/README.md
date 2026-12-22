# Flavours and Fresh: database (step 1)

Supabase Postgres schema, security rules and sample products.

```
supabase/
  migrations/
    20261221000001_schema.sql           tables, types, updated_at triggers
    20261221000002_order_functions.sql  place_order(), get_order_status(), cancel/stock trigger
    20261221000003_security.sql         RLS, grants, realtime, product-images bucket
  seed.sql                              16 sample products in 4 categories
  tests/                                runs everything on plain Postgres with Supabase-like roles
```

## Design in short

- **Money is integer paise.** ₹175.00 is stored as `17500`. No floating point anywhere.
- **Selling by weight or piece.** A product has `sell_unit` (`weight` or `piece`) and `stock_qty` in grams or pieces. What a shopper picks is a `product_options` row such as "250 g" (`base_qty = 250`) or "Pack of 6" (`base_qty = 6`), each with its own price. Each option can be priced on its own, so 1 kg can be cheaper per gram than 250 g. `stock_qty = NULL` means stock isn't tracked for that product.
- **The browser never sends prices.** The cart sends `[{option_id, quantity}]` to `place_order()`. The function looks up prices, checks the store is open, checks stock, applies the minimum order and delivery charge, writes the order and items, and reduces stock, all in one transaction. Product rows are locked, so two people can't buy the last kilo at the same time.
- **Order items are snapshots.** Name, label and price are copied into `order_items`, so changing a price later never changes old orders.
- **Customers have no account.** `place_order()` returns a random `public_token`. The confirmation page calls `get_order_status(token)`, which returns status, ETA, items and totals, but no name, phone or address.
- **Delivery time.** `store_settings.delivery_eta_minutes` sets each new order's `estimated_delivery_at`. Admins can change it for a single order.
- **Cancelling returns stock.** When an admin sets an order to `cancelled`, a trigger adds the stock back. A cancelled order can't be reopened.
- **Flood protection.** By default a phone number can place at most 3 orders in 10 minutes (`max_orders_per_phone_10min`). This is basic. A Cloudflare Turnstile check can be added in step 3 if spam shows up.

## Who can do what

| | shopper (anon key) | logged-in non-admin | admin |
|---|---|---|---|
| Active categories, products, options | read | read | read and write, including inactive ones |
| Store settings | read | read | read and update |
| Orders, order items | no access | sees nothing | read. Can update status, payment status, ETA and customer details. Can't change prices or totals |
| `place_order`, `get_order_status` | yes | yes | yes |
| Product photos bucket | public URLs | none | upload, replace and delete |

On top of RLS, table grants are reset explicitly, so a policy mistake still can't open up writes. Realtime is turned on for `orders` and honours the same policies, so only admins receive new-order events.

## Setting up on Supabase

1. Create a project (Mumbai region is closest).
2. Run the three migration files **in order**, then `seed.sql`, in the SQL editor. Or use the CLI: `supabase link` then `supabase db push`, with `supabase db reset` for local dev, which also runs `seed.sql`.
3. **Authentication → Sign In / Providers:** turn off "Allow new users to sign up". Then add the admin under **Authentication → Users → Add user**.
4. Make that user an admin in the SQL editor:
   ```sql
   insert into public.admins (user_id)
   select id from auth.users where email = 'you@example.com';
   ```
5. The frontend only ever gets the **project URL and anon (publishable) key**. The service role / secret key goes only into Edge Function secrets (Telegram in step 5).

## Calling it from the frontend

```ts
const { data, error } = await supabase.rpc('place_order', {
  p_customer_name: name,
  p_phone: phone,                 // "+91 98765 43210" is fine, it is normalised
  p_address: address,
  p_payment_method: 'cod',        // or 'upi'
  p_items: cart.map(l => ({ option_id: l.optionId, quantity: l.qty })),
  p_landmark: landmark,           // optional
  p_notes: notes,                 // optional
});
// data[0] = { public_token, order_number, subtotal_paise, delivery_charge_paise, total_paise, estimated_delivery_at }
// error.message is a code below, error.details is a sentence you can show the customer
```

Error codes: `STORE_CLOSED`, `INVALID_NAME`, `INVALID_PHONE`, `INVALID_ADDRESS`, `TEXT_TOO_LONG`, `INVALID_PAYMENT`, `TOO_MANY_ORDERS`, `EMPTY_CART`, `CART_TOO_LARGE`, `INVALID_ITEM`, `ITEM_UNAVAILABLE`, `OUT_OF_STOCK`, `BELOW_MINIMUM`. When an admin tries to reopen a cancelled order, the error is `ORDER_CANCELLED`.

## Running the tests

You need a local Postgres 15 or newer and a superuser connection:

```
PGHOST=localhost PGUSER=postgres bash supabase/tests/run.sh
```

It creates a throwaway database, adds minimal stand-ins for Supabase's `auth`, `storage` and roles, runs the migrations and seed, then runs 31 checks and 23 expected rejections across shopper, non-admin and admin roles.

## Backups (free plan has none)

Export regularly, for example weekly, with the database connection string from **Project Settings → Database**:

```
supabase db dump --db-url "$DB_URL" -f backup-schema.sql
supabase db dump --db-url "$DB_URL" --data-only -f backup-data-$(date +%F).sql
```

The admin page can also get a "Download orders CSV" button in step 4.

## Placeholders to replace

- The sample products, prices and stock in `seed.sql`
- `upi_id` in `seed.sql` (`flavoursandfresh@upi` is a placeholder)
- Delivery charge ₹30, free delivery above ₹500, minimum order ₹100, ETA 45 minutes. All of these live in `store_settings` and can be edited from the admin page later.
- Store hours: for now there is a manual open/closed switch, `is_accepting_orders`. Automatic hours can be added once you decide them.


# go through the codebase or folder that is present and tell me what you understand from that.. after that i will tell you what should be done
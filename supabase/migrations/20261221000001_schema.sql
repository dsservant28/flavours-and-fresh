-- Flavours and Fresh: core schema
-- All money is stored as whole paise (integer). ₹45.50 = 4550.
-- Stock is stored in base units: grams for weight items, pieces/packets for piece items.

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------
create type public.sell_unit as enum ('weight', 'piece');
create type public.order_status as enum ('new', 'accepted', 'out_for_delivery', 'delivered', 'cancelled');
create type public.payment_method as enum ('cod', 'upi');
create type public.payment_status as enum ('pending', 'paid');

-- ---------------------------------------------------------------------------
-- Admins: a row here is what makes a logged-in Supabase Auth user an admin.
-- ---------------------------------------------------------------------------
create table public.admins (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins where user_id = (select auth.uid())
  );
$$;

-- ---------------------------------------------------------------------------
-- Catalog
-- ---------------------------------------------------------------------------
create table public.categories (
  id         bigint generated always as identity primary key,
  name       text not null unique check (length(trim(name)) between 1 and 60),
  sort_order int  not null default 0,
  is_active  boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.products (
  id          bigint generated always as identity primary key,
  category_id bigint references public.categories (id) on delete set null,
  name        text not null check (length(trim(name)) between 1 and 120),
  description text check (length(description) <= 1000),
  image_url   text,
  sell_unit   public.sell_unit not null,
  -- grams (weight) or pieces (piece). NULL = stock not tracked, always available.
  stock_qty   int check (stock_qty >= 0),
  is_active   boolean not null default true,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index products_category_idx on public.products (category_id);

-- What the customer actually picks: "250 g", "1 kg", "1 piece", "Pack of 6".
create table public.product_options (
  id          bigint generated always as identity primary key,
  product_id  bigint not null references public.products (id) on delete cascade,
  label       text not null check (length(trim(label)) between 1 and 40),
  -- how much stock one of this option uses: 250 for "250 g", 1 for "1 piece"
  base_qty    int not null check (base_qty > 0),
  price_paise int not null check (price_paise > 0),
  mrp_paise   int check (mrp_paise is null or mrp_paise >= price_paise),
  is_active   boolean not null default true,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (product_id, label)
);
create index product_options_product_idx on public.product_options (product_id);

-- ---------------------------------------------------------------------------
-- Store settings (single row)
-- ---------------------------------------------------------------------------
create table public.store_settings (
  id                      smallint primary key default 1 check (id = 1),
  store_name              text not null default 'Flavours and Fresh',
  is_accepting_orders     boolean not null default true,
  closed_message          text not null default 'We are closed right now. Please order again during store hours.',
  delivery_eta_minutes    int not null default 45 check (delivery_eta_minutes between 5 and 1440),
  delivery_charge_paise   int not null default 0 check (delivery_charge_paise >= 0),
  free_delivery_min_paise int check (free_delivery_min_paise >= 0),   -- NULL = never free
  min_order_paise         int not null default 0 check (min_order_paise >= 0),
  max_lines_per_order     int not null default 40 check (max_lines_per_order between 1 and 200),
  max_orders_per_phone_10min int not null default 3 check (max_orders_per_phone_10min >= 1),
  upi_id                  text,     -- public: shown to customers for UPI payment
  upi_payee_name          text,
  updated_at              timestamptz not null default now()
);
insert into public.store_settings (id) values (1);

-- ---------------------------------------------------------------------------
-- Orders
-- ---------------------------------------------------------------------------
create table public.orders (
  id                    uuid primary key default gen_random_uuid(),
  order_number          bigint generated always as identity (start with 1001) unique,
  -- unguessable id the customer keeps to view their own order status
  public_token          uuid not null unique default gen_random_uuid(),
  customer_name         text not null check (length(trim(customer_name)) between 1 and 100),
  phone                 text not null check (phone ~ '^[6-9][0-9]{9}$'),
  address               text not null check (length(trim(address)) between 5 and 500),
  landmark              text check (length(landmark) <= 200),
  notes                 text check (length(notes) <= 500),
  payment_method        public.payment_method not null,
  payment_status        public.payment_status not null default 'pending',
  status                public.order_status not null default 'new',
  subtotal_paise        int not null check (subtotal_paise >= 0),
  delivery_charge_paise int not null check (delivery_charge_paise >= 0),
  total_paise           int not null check (total_paise = subtotal_paise + delivery_charge_paise),
  estimated_delivery_at timestamptz not null,
  status_changed_at     timestamptz not null default now(),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);
create index orders_created_idx on public.orders (created_at desc);
create index orders_status_idx on public.orders (status) where status not in ('delivered', 'cancelled');
create index orders_phone_created_idx on public.orders (phone, created_at desc);

create table public.order_items (
  id               bigint generated always as identity primary key,
  order_id         uuid not null references public.orders (id) on delete cascade,
  product_id       bigint references public.products (id) on delete set null,
  option_id        bigint references public.product_options (id) on delete set null,
  -- snapshot at order time, so later price/name edits never change old orders
  product_name     text not null,
  option_label     text not null,
  sell_unit        public.sell_unit not null,
  base_qty         int not null,
  unit_price_paise int not null check (unit_price_paise > 0),
  quantity         int not null check (quantity between 1 and 50),
  line_total_paise int not null check (line_total_paise = unit_price_paise * quantity)
);
create index order_items_order_idx on public.order_items (order_id);

-- ---------------------------------------------------------------------------
-- updated_at maintenance
-- ---------------------------------------------------------------------------
create or replace function public.tg_set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger products_updated_at before update on public.products
  for each row execute function public.tg_set_updated_at();
create trigger product_options_updated_at before update on public.product_options
  for each row execute function public.tg_set_updated_at();
create trigger store_settings_updated_at before update on public.store_settings
  for each row execute function public.tg_set_updated_at();
create trigger orders_updated_at before update on public.orders
  for each row execute function public.tg_set_updated_at();

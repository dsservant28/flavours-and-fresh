-- Sample catalog for development. Replace with real products, prices and photos.
-- Prices are in paise (₹1 = 100). Stock: grams for weight items, pieces for piece items.

update public.store_settings
   set delivery_eta_minutes    = 45,
       delivery_charge_paise   = 3000,    -- ₹30
       free_delivery_min_paise = 50000,   -- free above ₹500
       min_order_paise         = 10000,   -- ₹100 minimum
       upi_id                  = 'flavoursandfresh@upi',   -- placeholder
       upi_payee_name          = 'Flavours and Fresh'
 where id = 1;

insert into public.categories (name, sort_order) values
  ('Fruits', 1), ('Vegetables', 2), ('Sweets', 3), ('Healthy Snacks', 4);

with p as (
  insert into public.products (category_id, name, description, sell_unit, stock_qty, sort_order)
  select c.id, v.name, v.description, v.sell_unit::public.sell_unit, v.stock_qty, v.sort_order
    from (values
      ('Fruits',         'Banana (Robusta)',      'Ripe, ready to eat.',                 'piece',  120,   1),
      ('Fruits',         'Apple (Shimla)',        'Crisp and sweet.',                    'weight', 20000, 2),
      ('Fruits',         'Pomegranate',           'Juicy red arils.',                    'weight', 10000, 3),
      ('Fruits',         'Papaya',                'Whole fruit, about 1 kg each.',       'piece',  15,    4),
      ('Vegetables',     'Tomato',                'Farm fresh.',                         'weight', 30000, 1),
      ('Vegetables',     'Onion',                 'Nashik onions.',                      'weight', 50000, 2),
      ('Vegetables',     'Potato',                null,                                  'weight', 50000, 3),
      ('Vegetables',     'Coriander leaves',      'One bunch.',                          'piece',  40,    4),
      ('Vegetables',     'Spinach (Palak)',       'One bunch.',                          'piece',  30,    5),
      ('Sweets',         'Kaju Katli',            'Made fresh in store.',                'weight', 5000,  1),
      ('Sweets',         'Motichoor Ladoo',       null,                                  'weight', 5000,  2),
      ('Sweets',         'Gulab Jamun (tin)',     '1 kg tin.',                           'piece',  20,    3),
      ('Healthy Snacks', 'Roasted Makhana',       'Lightly salted, 100 g packet.',       'piece',  50,    1),
      ('Healthy Snacks', 'Ragi Cookies',          '200 g packet.',                       'piece',  40,    2),
      ('Healthy Snacks', 'Mixed Dry Fruits',      'Almonds, cashews, raisins.',          'weight', 8000,  3),
      ('Healthy Snacks', 'Peanut Chikki',         'Jaggery based. Stock not tracked.',   'piece',  null,  4)
    ) as v(category, name, description, sell_unit, stock_qty, sort_order)
    join public.categories c on c.name = v.category
  returning id, name
)
insert into public.product_options (product_id, label, base_qty, price_paise, mrp_paise, sort_order)
select p.id, o.label, o.base_qty, o.price_paise, o.mrp_paise, o.sort_order
  from p
  join (values
    ('Banana (Robusta)',  '6 pieces',  6,    4800,  null, 1),
    ('Banana (Robusta)',  '12 pieces', 12,   9000,  9600, 2),
    ('Apple (Shimla)',    '500 g',     500,  9000,  null, 1),
    ('Apple (Shimla)',    '1 kg',      1000, 17500, 18000, 2),
    ('Pomegranate',       '500 g',     500,  8000,  null, 1),
    ('Pomegranate',       '1 kg',      1000, 15500, 16000, 2),
    ('Papaya',            '1 piece',   1,    6000,  null, 1),
    ('Tomato',            '500 g',     500,  2000,  null, 1),
    ('Tomato',            '1 kg',      1000, 3800,  4000, 2),
    ('Onion',             '500 g',     500,  2200,  null, 1),
    ('Onion',             '1 kg',      1000, 4200,  4400, 2),
    ('Potato',            '500 g',     500,  1800,  null, 1),
    ('Potato',            '1 kg',      1000, 3400,  3600, 2),
    ('Coriander leaves',  '1 bunch',   1,    1000,  null, 1),
    ('Spinach (Palak)',   '1 bunch',   1,    2000,  null, 1),
    ('Kaju Katli',        '250 g',     250,  25000, null, 1),
    ('Kaju Katli',        '500 g',     500,  48000, null, 2),
    ('Kaju Katli',        '1 kg',      1000, 95000, null, 3),
    ('Motichoor Ladoo',   '250 g',     250,  12000, null, 1),
    ('Motichoor Ladoo',   '500 g',     500,  23000, null, 2),
    ('Motichoor Ladoo',   '1 kg',      1000, 45000, null, 3),
    ('Gulab Jamun (tin)', '1 tin',     1,    22000, 24000, 1),
    ('Roasted Makhana',   '1 packet',  1,    15000, 17500, 1),
    ('Ragi Cookies',      '1 packet',  1,    9000,  null, 1),
    ('Mixed Dry Fruits',  '250 g',     250,  30000, null, 1),
    ('Mixed Dry Fruits',  '500 g',     500,  58000, null, 2),
    ('Peanut Chikki',     '1 packet',  1,    4000,  null, 1)
  ) as o(product, label, base_qty, price_paise, mrp_paise, sort_order)
    on o.product = p.name;

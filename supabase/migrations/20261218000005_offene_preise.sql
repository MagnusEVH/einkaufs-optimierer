-- Offene Preise: Preise aus Open Prices (Open Food Facts, ODbL), Deutschland,
-- letzte 30 Tage. Jede Nacht von der Funktion `offene-preise` ersetzt.
-- Namensnennung Pflicht: "Open Prices / Open Food Facts, ODbL" wo angezeigt.
-- Lesen nur angemeldet (kein öffentlicher Spiegel), schreiben nur die Funktion.

create table public.open_prices (
  id bigint primary key,                               -- ID bei Open Prices
  product_code text not null check (product_code ~ '^[0-9]{6,14}$'),
  product_name text check (char_length(product_name) <= 200),
  brand text check (char_length(brand) <= 100),
  quantity text check (char_length(quantity) <= 40),
  chain text not null check (chain ~ '^[a-z_]{2,30}$'),
  postcode text check (postcode ~ '^[0-9]{5}$'),
  price_cents integer not null check (price_cents between 1 and 100000),
  discounted boolean not null default false,
  observed_on date not null,
  fetched_at timestamptz not null default now()
);

create index open_prices_chain on public.open_prices (chain, observed_on);
create index open_prices_code on public.open_prices (product_code);

create table public.open_price_runs (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  stored integer,
  note text check (char_length(note) <= 300)
);

alter table public.open_prices enable row level security;
alter table public.open_price_runs enable row level security;
revoke all on public.open_prices from public, anon, authenticated;
revoke all on public.open_price_runs from public, anon, authenticated;
grant select on public.open_prices to authenticated;
create policy open_prices_read on public.open_prices
  for select to authenticated using (observed_on > current_date - 31);

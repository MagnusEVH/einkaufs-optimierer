-- Gemeinschaftspreise: Bonpreise aller Konten (nur mit Einwilligung) als
-- Kettenpreise für alle. Niemand sieht einzelne Einkäufe: gelesen wird nur
-- gebündelt (Median), und nur wenn mindestens 2 Konten denselben Artikel bei
-- derselben Kette gemeldet haben.
--
--   set_price_sharing(enabled)       Einwilligung an/aus; aus löscht alles Eigene
--   share_observed_prices(items)     Bonpreise teilen (nur mit Einwilligung)
--   community_prices(region)         Median je Artikel und Kette, letzte 30 Tage
--
-- Region = erste zwei Ziffern der PLZ (grob, optional). Daten älter als 90
-- Tage werden beim Teilen gelöscht.

create table public.price_sharing_consent (
  user_id uuid primary key references auth.users (id) on delete cascade,
  consented_at timestamptz not null default now()
);

create table public.community_prices (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  product_id text not null check (product_id ~ '^[a-z0-9_-]{1,80}$'),
  chain text not null check (chain ~ '^[a-z_]{2,30}$'),
  region text check (region ~ '^[0-9]{2}$'),
  price_cents integer not null check (price_cents between 1 and 100000),
  observed_on date not null,
  created_at timestamptz not null default now(),
  unique (user_id, product_id, chain, observed_on)
);

create index community_prices_lookup on public.community_prices (chain, product_id, observed_on);

-- Kein direkter Zugriff, nur über die Funktionen unten
alter table public.price_sharing_consent enable row level security;
alter table public.community_prices enable row level security;
revoke all on public.price_sharing_consent from public, anon, authenticated;
revoke all on public.community_prices from public, anon, authenticated;

create or replace function public.set_price_sharing(enabled boolean)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if enabled then
    insert into public.price_sharing_consent (user_id) values (uid) on conflict (user_id) do nothing;
  else
    -- Widerruf: Einwilligung und alle geteilten Preise weg
    delete from public.price_sharing_consent where user_id = uid;
    delete from public.community_prices where user_id = uid;
  end if;
  return enabled;
end;
$$;

create or replace function public.price_sharing_enabled()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (select 1 from public.price_sharing_consent where user_id = auth.uid());
$$;

-- items: [{ product_id, chain, price_cents, observed_on: 'YYYY-MM-DD', region? }]
-- Liefert die Zahl der übernommenen Preise. Unplausible Zeilen (Format, Datum,
-- mehr als Faktor 3 neben dem Median der anderen) werden still übersprungen.
create or replace function public.share_observed_prices(items jsonb)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
  item jsonb;
  v_product text;
  v_chain text;
  v_region text;
  v_price integer;
  v_day date;
  v_median numeric;
  today_count integer;
  stored integer := 0;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if not exists (select 1 from public.price_sharing_consent where user_id = uid) then
    raise exception 'no consent' using errcode = '42501';
  end if;
  if jsonb_typeof(items) <> 'array' or jsonb_array_length(items) > 100 then
    raise exception 'bad items' using errcode = '22023';
  end if;

  delete from public.community_prices where observed_on < current_date - 90;

  select count(*) into today_count from public.community_prices
    where user_id = uid and created_at > now() - interval '1 day';

  for item in select * from jsonb_array_elements(items) loop
    exit when today_count + stored >= 300;
    begin
      v_product := item ->> 'product_id';
      v_chain := item ->> 'chain';
      v_region := nullif(item ->> 'region', '');
      v_price := (item ->> 'price_cents')::integer;
      v_day := (item ->> 'observed_on')::date;
    exception when others then
      continue;
    end;
    if v_product is null or v_product !~ '^[a-z0-9_-]{1,80}$'
       or v_chain is null or v_chain !~ '^[a-z_]{2,30}$'
       or (v_region is not null and v_region !~ '^[0-9]{2}$')
       or v_price is null or v_price not between 1 and 100000
       or v_day is null or v_day < current_date - 60 or v_day > current_date + 1 then
      continue;
    end if;

    -- Plausibel? Gegen den Median der anderen (wenn es genug gibt)
    v_median := null;
    select percentile_cont(0.5) within group (order by price_cents) into v_median
      from public.community_prices
      where chain = v_chain and product_id = v_product and user_id <> uid
        and observed_on > current_date - 30
      having count(distinct user_id) >= 3;
    if v_median is not null and (v_price > v_median * 3 or v_price * 3 < v_median) then
      continue;
    end if;

    insert into public.community_prices (user_id, product_id, chain, region, price_cents, observed_on)
      values (uid, v_product, v_chain, v_region, v_price, v_day)
      on conflict (user_id, product_id, chain, observed_on)
      do update set price_cents = excluded.price_cents, region = excluded.region, created_at = now();
    stored := stored + 1;
  end loop;
  return stored;
end;
$$;

-- Gebündelt, ohne Konten: nur Gruppen mit mindestens 2 Konten
create or replace function public.community_prices(p_region text default null)
returns table (product_id text, chain text, median_cents integer, samples integer, contributors integer, last_seen date)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select c.product_id, c.chain,
         round(percentile_cont(0.5) within group (order by c.price_cents))::integer,
         count(*)::integer, count(distinct c.user_id)::integer, max(c.observed_on)
    from public.community_prices c
   where c.observed_on > current_date - 30
     and (p_region is null or c.region = p_region)
   group by c.product_id, c.chain
  having count(distinct c.user_id) >= 2;
$$;

revoke execute on function public.set_price_sharing(boolean) from public, anon;
revoke execute on function public.price_sharing_enabled() from public, anon;
revoke execute on function public.share_observed_prices(jsonb) from public, anon;
revoke execute on function public.community_prices(text) from public, anon;
grant execute on function public.set_price_sharing(boolean) to authenticated;
grant execute on function public.price_sharing_enabled() to authenticated;
grant execute on function public.share_observed_prices(jsonb) to authenticated;
grant execute on function public.community_prices(text) to authenticated;

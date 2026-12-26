-- ============================================================================
-- Kompakter Preisspeicher, sparsamer Abruf, Gemeinschaftspreise mit Rückfall
-- (additiv, Messung: supabase/tests/groesse.mjs)
--
-- 1. Schema open_data: Produkte, Ketten, aktueller Preis, Verlauf.
--    Quelle ist nur Open Prices (Open Food Facts, Lizenz ODbL). Die Lizenz
--    verlangt, eine abgeleitete Datenbank wieder offen weiterzugeben. Darum
--    liegt sie in einem eigenen Schema und wird NIE mit Nutzerdaten
--    (public.community_prices) gemischt. PrijsProfeet (höchstens 24 h, kein
--    Verlauf) bleibt in chain_offers, marktguru kommt hier nicht hinein.
-- 2. public.ingest_open_prices(rows)  einspielen, nur service_role, atomar
--    public.current_prices(have)      lesen, nur angemeldet
-- 3. public.community_prices(region)  Region bevorzugt, sonst bundesweit
-- 4. Löschfristen für die neuen Tabellen, drei ungenutzte Indizes weg
--
-- Medianregel: je EAN und Kette zählen nur nicht rabattierte Preise der letzten
-- 180 Tage, davon nur die 30 Tage bis zur JÜNGSTEN Beobachtung. Gibt es etwas
-- aus dem letzten Monat, zählt also der letzte Monat, sonst der jüngste
-- verfügbare. Der Bezug auf die jüngste Beobachtung (statt auf heute) sorgt
-- dafür, dass sich ein Preis nie allein durch Zeitablauf ändert: weniger
-- Schreiben, weniger neue Versionen, weniger Übertragung.
--
-- Rohpreise: Die 180 Tage stehen in der Tagesdatei (Branch preisdaten) und
-- werden hier nicht noch einmal abgelegt. public.open_prices behält nur die 30
-- Tage, die ältere App-Stände lesen (Policy unverändert).
-- ============================================================================

create schema open_data;
comment on schema open_data is 'Open Prices / Open Food Facts, ODbL 1.0. Getrennt von Nutzerdaten halten, nicht mischen.';
revoke all on schema open_data from public, anon, authenticated, service_role;

create table open_data.products (
  id int generated always as identity primary key,
  ean text not null unique check (ean ~ '^[0-9]{6,14}$'),  -- Text: führende Nullen zählen
  name text not null check (char_length(name) between 1 and 200),
  brand text check (char_length(brand) <= 100),
  quantity text check (char_length(quantity) <= 40)          -- "500 g"
);

create table open_data.chains (
  id smallint generated always as identity primary key,
  key text not null unique check (key ~ '^[a-z_]{2,30}$')
);

-- Spalten von breit nach schmal, damit kein Platz durch Ausrichtung verloren
-- geht (48 Byte je Zeile). Der Primärschlüssel ist der einzige Index.
create table open_data.current_prices (
  product_id int not null references open_data.products (id) on delete cascade,
  price_cents int not null check (price_cents between 1 and 100000),
  last_seen date not null,
  chain_id smallint not null references open_data.chains (id),
  source smallint not null default 1 check (source = 1),     -- 1 = Open Prices
  samples smallint not null check (samples > 0),
  primary key (product_id, chain_id, source)
);

-- Eine Zeile je Preisänderung (nicht je Tag), changed_on = Tag der Feststellung
create table open_data.price_history (
  product_id int not null references open_data.products (id) on delete cascade,
  price_cents int not null check (price_cents between 1 and 100000),
  changed_on date not null,
  chain_id smallint not null references open_data.chains (id),
  source smallint not null default 1 check (source = 1),
  primary key (product_id, chain_id, source, changed_on)
);

-- Genau eine Zeile: Prüfsumme des Inhalts, den current_prices ausliefert
create table open_data.state (
  only_row boolean primary key default true check (only_row),
  version text not null
);

alter table open_data.products enable row level security;
alter table open_data.chains enable row level security;
alter table open_data.current_prices enable row level security;
alter table open_data.price_history enable row level security;
alter table open_data.state enable row level security;
revoke all on all tables in schema open_data from public, anon, authenticated, service_role;

-- Ungenutzte Indizes: Die App liest open_prices ohne Filter auf Kette oder EAN,
-- die Funktion arbeitet über die ID. app_events wird nur über die
-- admin_*-Funktionen, track_events und my_data_export gelesen; keine Abfrage
-- filtert nach session_id (admin_paths filtert nach name und at).
drop index public.open_prices_chain;
drop index public.open_prices_code;
drop index public.app_events_session_idx;

-- ----------------------------------------------------------------------------
-- Lesen
-- ----------------------------------------------------------------------------

-- Inhalt für die App. Reihenfolge fest (Kette, EAN), damit gleicher Inhalt
-- immer dieselbe Prüfsumme ergibt.
create function open_data.payload()
returns jsonb
language sql stable set search_path = ''
as $$
  with ch as (
    select c.id, c.key, row_number() over (order by c.key collate "C") - 1 as idx
    from open_data.chains c
    where exists (select 1 from open_data.current_prices x where x.chain_id = c.id)
  ), prices as (
    select x.product_id,
           jsonb_agg(jsonb_build_array(ch.idx, x.price_cents, x.samples, x.last_seen) order by ch.idx) as list
    from open_data.current_prices x join ch on ch.id = x.chain_id
    group by x.product_id
  )
  select jsonb_build_object(
    'chains', coalesce((select jsonb_agg(ch.key order by ch.idx) from ch), '[]'::jsonb),
    'p', coalesce((select jsonb_agg(jsonb_build_array(p.ean, p.name, p.brand, p.quantity, prices.list) order by p.ean collate "C")
                   from prices join open_data.products p on p.id = prices.product_id), '[]'::jsonb));
$$;

create function open_data.refresh_version()
returns text
language plpgsql volatile set search_path = ''
as $$
declare
  v text := left(md5(open_data.payload()::text), 16);
begin
  insert into open_data.state as s (version) values (v)
    on conflict (only_row) do update set version = excluded.version where s.version <> excluded.version;
  return v;
end
$$;
select open_data.refresh_version();

-- p_have = Version, die die App schon hat. Unverändert → nur {"v","same"}.
create function public.current_prices(p_have text default null)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v text := (select s.version from open_data.state s);
begin
  if p_have = v then
    return jsonb_build_object('v', v, 'same', true);
  end if;
  return jsonb_build_object('v', v) || open_data.payload();
end
$$;

-- ----------------------------------------------------------------------------
-- Einspielen: der vollständige Bestand der letzten 180 Tage, in einem Zug.
-- Was nicht dabei ist, gilt als entfallen. Unveränderte Zeilen werden nicht
-- angefasst (leere Updates blähen Tabellen auf).
-- rows: [{ id, product_code, product_name, brand, quantity, chain,
--          price_cents, discounted, observed_on }]
-- ----------------------------------------------------------------------------
create function public.ingest_open_prices(p_rows jsonb)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  r jsonb;
  n int;
  v_changed int := 0;
begin
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) = 0 then
    raise exception 'bad rows' using errcode = '22023';  -- nie versehentlich alles leeren
  end if;
  perform pg_advisory_xact_lock(hashtext('ingest_open_prices'));

  drop table if exists pg_temp.open_obs;
  create temp table open_obs on commit drop as
    select distinct on (x.id) x.*
    from jsonb_to_recordset(p_rows) as x (id bigint, product_code text, product_name text, brand text,
      quantity text, chain text, price_cents int, discounted boolean, observed_on date)
    where x.observed_on between current_date - 180 and current_date + 1
    order by x.id;
  if not exists (select 1 from pg_temp.open_obs) then
    raise exception 'no current rows' using errcode = '22023';
  end if;
  analyze pg_temp.open_obs;
  r := jsonb_build_object('observations', (select count(*) from pg_temp.open_obs));

  -- Ältere App-Stände: Rohpreise der letzten 30 Tage
  delete from public.open_prices o
    where not exists (select 1 from pg_temp.open_obs x where x.id = o.id and x.observed_on >= current_date - 30);
  insert into public.open_prices as o
      (id, product_code, product_name, brand, quantity, chain, price_cents, discounted, observed_on)
    select x.id, x.product_code, x.product_name, x.brand, x.quantity, x.chain, x.price_cents,
           coalesce(x.discounted, false), x.observed_on
    from pg_temp.open_obs x where x.observed_on >= current_date - 30
    on conflict (id) do update set product_code = excluded.product_code, product_name = excluded.product_name,
      brand = excluded.brand, quantity = excluded.quantity, chain = excluded.chain,
      price_cents = excluded.price_cents, discounted = excluded.discounted,
      observed_on = excluded.observed_on, fetched_at = now()
    where (o.product_code, o.product_name, o.brand, o.quantity, o.chain, o.price_cents, o.discounted, o.observed_on)
      is distinct from (excluded.product_code, excluded.product_name, excluded.brand, excluded.quantity,
        excluded.chain, excluded.price_cents, excluded.discounted, excluded.observed_on);

  -- Ab hier nur reguläre Preise mit Produktnamen
  delete from pg_temp.open_obs x where coalesce(x.discounted, false) or x.product_name is null;

  insert into open_data.chains (key)
    select distinct x.chain from pg_temp.open_obs x
    where not exists (select 1 from open_data.chains c where c.key = x.chain);

  -- Produktangaben aus der jüngsten Beobachtung. Erst ändern, dann neue anlegen
  -- (ein Upsert würde bei jedem Lauf für jede Zeile eine Nummer verbrauchen).
  with latest as (
    select distinct on (x.product_code) x.product_code, x.product_name, x.brand, x.quantity
    from pg_temp.open_obs x order by x.product_code, x.observed_on desc, x.id desc
  ), upd as (
    update open_data.products p set name = l.product_name, brand = l.brand, quantity = l.quantity
    from latest l
    where p.ean = l.product_code
      and (p.name, p.brand, p.quantity) is distinct from (l.product_name, l.brand, l.quantity)
    returning 1
  ), ins as (
    insert into open_data.products (ean, name, brand, quantity)
    select l.product_code, l.product_name, l.brand, l.quantity from latest l
    where not exists (select 1 from open_data.products p where p.ean = l.product_code)
    returning 1
  )
  select (select count(*) from upd) + (select count(*) from ins) into n;
  v_changed := v_changed + n;
  r := r || jsonb_build_object('products', n);

  -- Median (Regel siehe Kopf), dann nur die Unterschiede schreiben
  with obs as materialized (
    select p.id as product_id, c.id as chain_id, x.price_cents, x.observed_on,
           max(x.observed_on) over (partition by p.id, c.id) as newest
    from pg_temp.open_obs x
    join open_data.products p on p.ean = x.product_code
    join open_data.chains c on c.key = x.chain
  ), m as materialized (
    select o.product_id, o.chain_id,
           round((percentile_cont(0.5) within group (order by o.price_cents))::numeric)::int as price_cents,
           least(count(*), 32767)::smallint as samples,
           o.newest as last_seen
    from obs o where o.observed_on > o.newest - 30
    group by o.product_id, o.chain_id, o.newest
  ), del as (
    delete from open_data.current_prices k
    where k.source = 1
      and not exists (select 1 from m where m.product_id = k.product_id and m.chain_id = k.chain_id)
    returning 1
  ), upd as (
    update open_data.current_prices k
      set price_cents = m.price_cents, samples = m.samples, last_seen = m.last_seen
    from m
    where k.product_id = m.product_id and k.chain_id = m.chain_id and k.source = 1
      and (k.price_cents, k.samples, k.last_seen) is distinct from (m.price_cents, m.samples, m.last_seen)
    returning 1
  ), ins as (
    insert into open_data.current_prices (product_id, chain_id, price_cents, samples, last_seen)
    select m.product_id, m.chain_id, m.price_cents, m.samples, m.last_seen from m
    where not exists (select 1 from open_data.current_prices k
      where k.product_id = m.product_id and k.chain_id = m.chain_id and k.source = 1)
    returning 1
  ), hist as (
    insert into open_data.price_history (product_id, chain_id, price_cents, changed_on)
    select m.product_id, m.chain_id, m.price_cents, current_date from m
    where m.price_cents is distinct from (
      select h.price_cents from open_data.price_history h
      where h.product_id = m.product_id and h.chain_id = m.chain_id and h.source = 1
      order by h.changed_on desc limit 1)
    on conflict (product_id, chain_id, source, changed_on) do update set price_cents = excluded.price_cents
    returning 1
  )
  select jsonb_build_object('added', (select count(*) from ins), 'updated', (select count(*) from upd),
    'removed', (select count(*) from del), 'history', (select count(*) from hist)) || r into r;
  v_changed := v_changed + (r ->> 'added')::int + (r ->> 'updated')::int + (r ->> 'removed')::int;

  -- Produkte ohne Preis und ohne Verlauf braucht niemand mehr
  delete from open_data.products p
    where not exists (select 1 from open_data.current_prices k where k.product_id = p.id)
      and not exists (select 1 from open_data.price_history h where h.product_id = p.id);

  if v_changed > 0 then
    perform open_data.refresh_version();
  end if;
  return r || jsonb_build_object('version', (select s.version from open_data.state s));
end
$$;

revoke all on function open_data.payload(), open_data.refresh_version() from public, anon, authenticated, service_role;
revoke all on function public.current_prices(text), public.ingest_open_prices(jsonb)
  from public, anon, authenticated, service_role;
grant execute on function public.current_prices(text) to authenticated;
grant execute on function public.ingest_open_prices(jsonb) to service_role;

-- Vorhandene Rohpreise gleich übernehmen, damit neue App-Stände sofort etwas sehen
do $$
declare
  v_rows jsonb := (select jsonb_agg(to_jsonb(o)) from public.open_prices o where o.observed_on >= current_date - 30);
begin
  if v_rows is not null then
    perform public.ingest_open_prices(v_rows);
  end if;
end
$$;

-- ----------------------------------------------------------------------------
-- Gemeinschaftspreise: je Artikel und Kette der Preis der Region, sonst
-- bundesweit. Beides erst ab 2 verschiedenen Konten.
--
-- Kein Rückschluss durch Vergleich von Region und bundesweit: Wer alle Regionen
-- und bundesweit abfragt, kann abziehen. Bliebe dabei genau EIN Konto übrig
-- (z. B. bundesweit 3 Konten, Region 55 davon 2), wäre dessen Preis ableitbar.
-- Darum gibt es Regionswerte für einen Artikel nur, wenn außerhalb aller
-- zeigbaren Regionen kein Konto oder mindestens 2 Konten übrig bleiben. Sonst
-- sehen alle Regionen den bundesweiten Wert, ohne Hinweis auf den Grund.
-- ----------------------------------------------------------------------------
create or replace function public.community_prices(p_region text default null)
returns table (product_id text, chain text, median_cents integer, samples integer, contributors integer, last_seen date)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with recent as (
    select c.product_id, c.chain, c.region, c.user_id, c.price_cents, c.observed_on
      from public.community_prices c
     where c.observed_on > current_date - 30
  ), shown as (        -- Regionen, die für sich genug Konten haben
    select r.product_id, r.chain, r.region
      from recent r
     where r.region is not null
     group by r.product_id, r.chain, r.region
    having count(distinct r.user_id) >= 2
  ), leftover as (     -- genau ein Konto außerhalb davon: keine Regionswerte
    select r.product_id, r.chain
      from recent r
     where not exists (select 1 from shown s
                        where s.product_id = r.product_id and s.chain = r.chain and s.region = r.region)
     group by r.product_id, r.chain
    having count(distinct r.user_id) = 1
  ), regional as (
    select s.product_id, s.chain
      from shown s
     where s.region = p_region
       and not exists (select 1 from leftover l where l.product_id = s.product_id and l.chain = s.chain)
  )
  select r.product_id, r.chain,
         round(percentile_cont(0.5) within group (order by r.price_cents))::integer,
         count(*)::integer, count(distinct r.user_id)::integer, max(r.observed_on)
    from recent r
    left join regional g on g.product_id = r.product_id and g.chain = r.chain
   where g.product_id is null or r.region = p_region
   group by r.product_id, r.chain
  having count(distinct r.user_id) >= 2;
$$;

-- ----------------------------------------------------------------------------
-- Löschfristen: bisherige unverändert (20261227000001), neue am Ende
-- ----------------------------------------------------------------------------
create or replace function private.cleanup_old_data()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb := '{}'::jsonb;
  n int;
begin
  delete from public.app_events where at < now() - interval '180 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('app_events', n);

  delete from public.receipt_inbox where received_at < now() - interval '30 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('receipt_inbox', n);

  delete from public.community_prices where observed_on < current_date - 90;
  get diagnostics n = row_count; r := r || jsonb_build_object('community_prices', n);

  -- „Gibt's hier“ wird nach 180 Tagen nicht mehr angezeigt
  delete from public.product_reports where reported_at < now() - interval '180 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('product_reports', n);

  delete from public.map_api_usage where day < current_date - 30;
  get diagnostics n = row_count; r := r || jsonb_build_object('map_api_usage', n);

  -- Vom Nutzer Gelöschtes bleibt 90 Tage als Merkposten, damit Geräte, die
  -- lange offline waren, es nicht wieder anlegen. Danach endgültig weg.
  delete from public.purchases where deleted_at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('purchases', n);
  delete from public.shopping_items where deleted_at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('shopping_items', n);

  -- Protokoll der Angebotssuchen (wer, wann) dient nur der Drossel je Stunde/Tag
  delete from public.offer_melder_runs where at < now() - interval '30 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('offer_melder_runs', n);
  -- Fehlversuche beim Einlösen: bisher nur beim nächsten Versuch gelöscht
  delete from private.invite_attempts where attempted_at < now() - interval '1 day';
  get diagnostics n = row_count; r := r || jsonb_build_object('invite_attempts', n);

  -- Preise: Verlauf 2 Jahre, aktueller Preis und Rohpreise auch dann nur 180
  -- bzw. 30 Tage, wenn das Einspielen länger ausfällt
  delete from open_data.price_history where changed_on < current_date - 730;
  get diagnostics n = row_count; r := r || jsonb_build_object('price_history', n);
  delete from public.open_prices where observed_on < current_date - 31;
  get diagnostics n = row_count; r := r || jsonb_build_object('open_prices', n);
  delete from open_data.current_prices where last_seen < current_date - 180;
  get diagnostics n = row_count; r := r || jsonb_build_object('current_prices', n);
  if n > 0 then
    perform open_data.refresh_version();
  end if;
  delete from open_data.products p
    where not exists (select 1 from open_data.current_prices k where k.product_id = p.id)
      and not exists (select 1 from open_data.price_history h where h.product_id = p.id);
  get diagnostics n = row_count; r := r || jsonb_build_object('price_products', n);

  -- Bedingung von PrijsProfeet, auch wenn die Funktion länger ausfällt
  delete from public.chain_offers where fetched_at < now() - interval '24 hours';
  get diagnostics n = row_count; r := r || jsonb_build_object('chain_offers', n);

  -- Laufprotokolle der Preisfunktionen
  delete from public.open_price_runs where at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('open_price_runs', n);
  delete from public.chain_offer_runs where at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('chain_offer_runs', n);

  return r;
end
$$;
revoke all on function private.cleanup_old_data() from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- Angebotsmelder: erledigte Abfragen je Lauf ("Marke|PLZ", ohne Konto), damit
-- eine Wiederholung nur Fehlendes holt und marktguru nicht öfter gefragt wird.
-- ----------------------------------------------------------------------------
alter table public.offer_melder_runs add column done text[];

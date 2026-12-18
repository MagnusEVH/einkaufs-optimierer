-- ============================================================================
-- Kettenangebote aus der PrijsProfeet-API (Recherche 18.12.2026).
--
-- PrijsProfeet liefert jede Nacht die Prospekt-Angebote einzelner Ketten
-- (ohne Key: ALDI Süd; mit kostenlosem Key: ALDI Nord, Penny, Netto (Nord),
-- Denns). Der Gratis-Plan erlaubt kommerzielle Nutzung, verlangt aber:
--   * sichtbaren Link "PrijsProfeet" überall, wo die Daten erscheinen
--   * Zwischenspeichern höchstens 24 Stunden
--   * keinen Weiterverkauf und kein Anbieten als eigener Datenfeed
--   * Key nur auf dem Server
-- Darum: Schreiben nur die Funktion supabase/functions/kettenangebote
-- (service_role), Lesen nur für angemeldete Konten (kein öffentlicher Feed),
-- und die Policy zeigt nur Zeilen, die höchstens 24 h alt sind.
-- Rein additiv.
-- ============================================================================

create table public.chain_offers (
  id text primary key check (char_length(id) <= 200),      -- product_id bei PrijsProfeet
  retailer text not null check (retailer ~ '^[a-z_]{2,30}$'), -- z. B. aldi_sued, netto_de
  name text not null check (char_length(name) between 1 and 300),
  brand text check (char_length(brand) <= 120),
  quantity text check (char_length(quantity) <= 60),
  price_cents int check (price_cents >= 0),
  original_price_cents int check (original_price_cents >= 0),
  unit_price_cents int check (unit_price_cents >= 0),        -- Grundpreis je unit
  unit text check (char_length(unit) <= 20),
  category text check (char_length(category) <= 60),
  valid_from date,
  valid_until date,
  product_url text check (char_length(product_url) <= 500),
  image_url text check (char_length(image_url) <= 500),
  source text not null default 'prijsprofeet' check (source in ('prijsprofeet')),
  fetched_at timestamptz not null default now()
);
create index chain_offers_retailer_idx on public.chain_offers (retailer, valid_until);

-- Protokoll und Drossel der Funktion
create table public.chain_offer_runs (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  counts jsonb not null default '{}'::jsonb,
  note text check (char_length(note) <= 300)
);
create index chain_offer_runs_at_idx on public.chain_offer_runs (at);

alter table public.chain_offers enable row level security;
alter table public.chain_offer_runs enable row level security;

revoke all on public.chain_offers from public, anon, authenticated;
revoke all on public.chain_offer_runs from public, anon, authenticated;
grant select on public.chain_offers to authenticated;

-- Nur frische Daten (Bedingung von PrijsProfeet: höchstens 24 h zwischenspeichern)
create policy chain_offers_fresh on public.chain_offers for select to authenticated
  using (fetched_at > now() - interval '24 hours');

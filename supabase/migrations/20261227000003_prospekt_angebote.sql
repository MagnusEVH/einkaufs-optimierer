-- ============================================================================
-- Prospekt-Angebote aus der eigenen Pipeline (Repo prospekt_pipeline, Lidl).
--
-- Der PC liest die Prospekte wöchentlich per KI aus und schickt alle noch
-- gültigen Angebote an die Funktion supabase/functions/prospekt-eingang.
-- Eigene Tabelle statt chain_offers: Dort gelten die Bedingungen von
-- PrijsProfeet (24 h, Quellenlink), und ältere App-Versionen nennen für jede
-- Zeile PrijsProfeet als Quelle.
--
-- Lesen: alle angemeldeten Konten, nur nicht Abgelaufenes. Schreiben: nur
-- service_role über replace_leaflet_offers (ganz oder gar nicht).
-- Abschalten: Secret PROSPEKT_EINGANG_SECRET löschen und
--   delete from public.leaflet_offers;
-- Rein additiv.
-- ============================================================================

create table public.leaflet_offers (
  id bigint generated always as identity primary key,
  retailer text not null check (retailer ~ '^[a-z_]{2,30}$'),
  name text not null check (char_length(name) between 1 and 300),
  brand text check (char_length(brand) <= 120),
  quantity text check (char_length(quantity) <= 60),
  price_cents int check (price_cents > 0),                   -- für alle Kunden
  original_price_cents int check (original_price_cents > 0),
  app_price_cents int check (app_price_cents > 0),           -- nur mit Händler-App
  unit_price_text text check (char_length(unit_price_text) <= 80), -- wörtlich, "1 kg = 4.98"
  note text check (char_length(note) <= 300),
  category text check (char_length(category) <= 60),
  valid_from date,
  valid_until date not null,
  received_at timestamptz not null default now(),
  check (price_cents is not null or app_price_cents is not null),
  check (valid_from is null or valid_from <= valid_until)
);
create index leaflet_offers_retailer_idx on public.leaflet_offers (retailer, valid_until);

alter table public.leaflet_offers enable row level security;
revoke all on public.leaflet_offers from public, anon, authenticated;
grant select on public.leaflet_offers to authenticated;
grant select, insert, delete on public.leaflet_offers to service_role;

create policy leaflet_offers_valid on public.leaflet_offers for select to authenticated
  using (valid_until >= (now() at time zone 'Europe/Berlin')::date);

-- Stand einer Kette in einer Transaktion ersetzen. Die Pipeline schickt immer
-- alles noch Gültige. Weniger als die Hälfte des bisherigen Stands heißt darum:
-- Lieferung unvollständig (z. B. Datenbank auf dem PC neu angelegt), nicht annehmen.
create function public.replace_leaflet_offers(p_retailer text, p_offers jsonb)
returns int
language plpgsql
security invoker
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Europe/Berlin')::date;
  before_count int;
  new_count int;
begin
  perform pg_advisory_xact_lock(hashtext('leaflet_offers:' || p_retailer));
  select count(*) into before_count from public.leaflet_offers
    where retailer = p_retailer and valid_until >= today;
  delete from public.leaflet_offers where retailer = p_retailer;
  insert into public.leaflet_offers (retailer, name, brand, quantity, price_cents, original_price_cents,
                                     app_price_cents, unit_price_text, note, category, valid_from, valid_until)
  select p_retailer, o.name, o.brand, o.quantity, o.price_cents, o.original_price_cents,
         o.app_price_cents, o.unit_price_text, o.note, o.category, o.valid_from, o.valid_until
  from jsonb_to_recordset(p_offers) as o(name text, brand text, quantity text, price_cents int,
    original_price_cents int, app_price_cents int, unit_price_text text, note text, category text,
    valid_from date, valid_until date)
  where o.valid_until >= today;
  get diagnostics new_count = row_count;
  if new_count * 2 < before_count then
    raise exception 'leaflet_offers_incomplete';
  end if;
  return new_count;
end
$$;
revoke all on function public.replace_leaflet_offers(text, jsonb) from public, anon, authenticated;
grant execute on function public.replace_leaflet_offers(text, jsonb) to service_role;

-- Ersetzt private.cleanup_old_data() aus 20261227000002, ergänzt leaflet_offers.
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

  -- Prospekt-Angebote (Lidl): nach Ablauf sofort überflüssig
  delete from public.leaflet_offers where valid_until < (now() at time zone 'Europe/Berlin')::date;
  get diagnostics n = row_count; r := r || jsonb_build_object('leaflet_offers', n);

  return r;
end
$$;
revoke all on function private.cleanup_old_data() from public, anon, authenticated;

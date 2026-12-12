-- ============================================================================
-- Preisverlauf für den Angebotsmelder (Freigabe Magnus 12.12.): Jedes Angebot,
-- das die tägliche Funktion zu einem gemerkten Produkt findet, bleibt hier
-- erhalten. offer_hits wird überschrieben und eine Woche nach Ablauf gelöscht;
-- dieser Verlauf nur angehängt und 2 Jahre aufbewahrt (Aufräumen in der
-- Funktion). Damit zeigt die App "so günstig wie lange nicht".
--
-- Schreiben nur die Funktion (service_role). Konten lesen wie bei offer_hits
-- nur, was zu ihren gemerkten Produkten passt. Rein additiv.
-- ============================================================================

create table public.offer_price_history (
  offer_id bigint not null,          -- Angebots-ID bei marktguru
  zip text not null check (zip ~ '^[0-9]{5}$'),
  brand text not null,
  product text not null,
  chain text not null,
  chain_name text,
  price_cents int,
  old_price_cents int,
  reference_price_cents int,
  unit text,
  valid_from date,
  valid_to date,
  first_seen timestamptz not null default now(),
  primary key (offer_id, zip)
);

create index offer_price_history_target_idx on public.offer_price_history (brand, product, zip, valid_from);

alter table public.offer_price_history enable row level security;

revoke all on public.offer_price_history from public, anon, authenticated;
grant select on public.offer_price_history to authenticated;

-- Gleiche Regel wie offer_hits_watched: eigene gemerkte Produkte und PLZ,
-- product = '*' für alles, dessen Marke den gemerkten Begriff enthält.
create policy offer_price_history_watched on public.offer_price_history for select to authenticated
  using (exists (
    select 1 from public.offer_watches w
    where w.user_id = (select auth.uid()) and w.zip = offer_price_history.zip
      and ((w.brand = offer_price_history.brand and w.product = offer_price_history.product)
           or (w.product = '*' and strpos(lower(offer_price_history.brand), lower(w.brand)) > 0))));

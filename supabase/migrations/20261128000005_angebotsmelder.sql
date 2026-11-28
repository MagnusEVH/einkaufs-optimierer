-- ============================================================================
-- Angebotsmelder (Wunsch 28.11.): Produkt merken (z. B. Monster Energy), die
-- App zeigt, wenn eine Kette in der Nähe es im Angebot hat.
--
-- Quelle: marktguru, inoffizielle Schnittstelle (bewusste Entscheidung von
-- Magnus, AGB-Risiko, siehe Vault "Recherche Angebots-Tracker"). Abgefragt
-- wird nur in der Edge Function supabase/functions/angebotsmelder, höchstens
-- einmal am Tag je Marke und PLZ, gemeinsam für alle Konten.
--
-- Gemerkt wird Marke + Produkt aus echten Treffern (nicht Freitext), weil die
-- Suche unscharf ist ("monster" findet auch Mon Chéri). Die Sorte steht in den
-- Angeboten meist nicht ("versch. Sorten").
--
-- Schreiben in offer_hits und offer_melder_runs nur die Funktion (service_role).
-- Konten sehen nur Treffer zu ihren eigenen gemerkten Produkten. Rein additiv.
-- ============================================================================

create table public.offer_watches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  brand text not null check (char_length(brand) between 1 and 80),
  product text not null check (char_length(product) between 1 and 120),
  zip text not null check (zip ~ '^[0-9]{5}$'),
  -- zuletzt angesehen: Treffer, die danach gefunden wurden, gelten als neu
  seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (user_id, brand, product, zip)
);
create index offer_watches_target_idx on public.offer_watches (brand, product, zip);

-- Höchstens 30 gemerkte Produkte pro Konto
create function private.limit_offer_watches()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if (select count(*) from public.offer_watches where user_id = new.user_id) >= 30 then
    raise exception 'too many watches' using errcode = 'P0001';
  end if;
  return new;
end
$$;
create trigger offer_watches_limit before insert on public.offer_watches
  for each row execute function private.limit_offer_watches();

create table public.offer_hits (
  offer_id bigint not null,          -- Angebots-ID bei marktguru
  zip text not null check (zip ~ '^[0-9]{5}$'),
  brand text not null,
  product text not null,
  chain text not null,               -- z. B. rewe, aldi-sued
  chain_name text,
  price_cents int,
  old_price_cents int,
  reference_price_cents int,         -- Grundpreis je unit
  unit text,
  description text check (char_length(description) <= 500),
  valid_from date,
  valid_to date,
  found_at timestamptz not null default now(),
  primary key (offer_id, zip)
);
create index offer_hits_target_idx on public.offer_hits (brand, product, zip, valid_to);

-- Protokoll der Funktion: täglicher Lauf (Drossel) und Suchen (je Konto gedrosselt)
create table public.offer_melder_runs (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('daily', 'search')),
  user_id uuid references auth.users (id) on delete cascade,
  at timestamptz not null default now(),
  requests int not null default 0,
  hits int not null default 0,
  note text check (char_length(note) <= 300)
);
create index offer_melder_runs_idx on public.offer_melder_runs (kind, at);

alter table public.offer_watches enable row level security;
alter table public.offer_hits enable row level security;
alter table public.offer_melder_runs enable row level security;

revoke all on public.offer_watches, public.offer_hits, public.offer_melder_runs from public, anon, authenticated;
grant select, insert, delete on public.offer_watches to authenticated;
grant update (seen_at) on public.offer_watches to authenticated;
grant select on public.offer_hits to authenticated;

create policy offer_watches_own_select on public.offer_watches for select to authenticated
  using (user_id = (select auth.uid()));
create policy offer_watches_own_insert on public.offer_watches for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy offer_watches_own_update on public.offer_watches for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy offer_watches_own_delete on public.offer_watches for delete to authenticated
  using (user_id = (select auth.uid()));

-- Treffer nur zu eigenen gemerkten Produkten (gleiche Marke, Produkt, PLZ).
-- product = '*': alles, dessen Marke den gemerkten Begriff enthält (für Dinge,
-- die gerade nicht im Angebot sind und darum nicht auswählbar waren).
create policy offer_hits_watched on public.offer_hits for select to authenticated
  using (exists (
    select 1 from public.offer_watches w
    where w.user_id = (select auth.uid()) and w.zip = offer_hits.zip
      and ((w.brand = offer_hits.brand and w.product = offer_hits.product)
           or (w.product = '*' and strpos(lower(offer_hits.brand), lower(w.brand)) > 0))));

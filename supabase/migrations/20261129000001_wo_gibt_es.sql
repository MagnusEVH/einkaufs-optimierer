-- ============================================================================
-- Wo gibt es Produkt X? (Schritt 4, Plan 29.11.): Meldungen „Gibt's hier“.
--
-- Ein Konto meldet: In Laden S gibt es Produkt P (optional mit Preis). Alle
-- Konten sehen die Meldungen, gebündelt je Laden und Produkt (Entscheidung
-- Magnus 29.11.: „Gibt's hier“ sieht jeder). Wer gemeldet hat, sieht nur der
-- Meldende selbst (sonst ließen sich Einkaufswege eines Kontos verfolgen).
--
-- Läden sind die IDs der Ladenliste in der App (app/assets/stores_osm.json,
-- z. B. "osm-n123", alte IDs "mb-bingen-aldi"); sie liegen nicht in der
-- Datenbank. product_key ist der normalisierte Produktname (klein, ohne
-- doppelte Leerzeichen), damit "Kimchi" und "kimchi " zusammenfallen.
--
-- Schreiben und Lesen nur über Funktionen (security definer):
--   report_product(store_id, product, price_cents) – melden oder bestätigen
--   reports_for_product(product)                    – Suche „Wo gibt es …?“
--   reports_for_store(store_id)                     – Laden-Detail
--   delete_report(store_id, product)                – eigene Meldung zurückziehen
-- Direkt auf der Tabelle: nur eigene Zeilen lesen. Rein additiv.
-- ============================================================================

create table public.product_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  store_id text not null check (store_id ~ '^[a-z0-9][a-z0-9-]{2,39}$'),
  product text not null check (char_length(product) between 2 and 80),
  product_key text not null check (char_length(product_key) between 2 and 80),
  price_cents int check (price_cents between 1 and 100000),
  reported_at timestamptz not null default now(),
  -- Eine Meldung je Konto, Laden und Produkt; erneutes Melden erneuert Datum und Preis
  unique (user_id, store_id, product_key)
);
create index product_reports_product_idx on public.product_reports (product_key, reported_at desc);
create index product_reports_store_idx on public.product_reports (store_id, reported_at desc);

alter table public.product_reports enable row level security;
revoke all on public.product_reports from public, anon, authenticated;
grant select on public.product_reports to authenticated;
create policy product_reports_own_select on public.product_reports for select to authenticated
  using (user_id = (select auth.uid()));

create function private.product_key(p text)
returns text
language sql immutable set search_path = ''
as $$ select regexp_replace(lower(btrim(p)), '\s+', ' ', 'g') $$;

-- Melden. Höchstens 30 neue oder erneuerte Meldungen in 24 Stunden je Konto.
create function public.report_product(p_store_id text, p_product text, p_price_cents int default null)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  clean text := regexp_replace(btrim(coalesce(p_product, '')), '\s+', ' ', 'g');
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if (select count(*) from public.product_reports
      where user_id = uid and reported_at > now() - interval '24 hours') >= 30 then
    raise exception 'too many reports' using errcode = 'P0001';
  end if;
  insert into public.product_reports (user_id, store_id, product, product_key, price_cents)
  values (uid, p_store_id, clean, private.product_key(clean), p_price_cents)
  on conflict (user_id, store_id, product_key) do update
    set reported_at = now(), price_cents = excluded.price_cents, product = excluded.product;
end
$$;

-- Gebündelt je Laden und Produkt, nur die letzten 180 Tage.
create function public.reports_for_product(p_product text)
returns table (store_id text, product text, reports bigint, last_reported timestamptz,
               last_price_cents int, mine boolean)
language sql stable security definer set search_path = ''
as $$
  select r.store_id,
         (array_agg(r.product order by r.reported_at desc))[1],
         count(*),
         max(r.reported_at),
         (array_agg(r.price_cents order by r.reported_at desc) filter (where r.price_cents is not null))[1],
         bool_or(r.user_id = auth.uid())
  from public.product_reports r
  where auth.uid() is not null
    and r.product_key = private.product_key(p_product)
    and r.reported_at > now() - interval '180 days'
  group by r.store_id
  order by max(r.reported_at) desc
  limit 200
$$;

create function public.reports_for_store(p_store_id text)
returns table (product text, product_key text, reports bigint, last_reported timestamptz,
               last_price_cents int, mine boolean)
language sql stable security definer set search_path = ''
as $$
  select (array_agg(r.product order by r.reported_at desc))[1],
         r.product_key,
         count(*),
         max(r.reported_at),
         (array_agg(r.price_cents order by r.reported_at desc) filter (where r.price_cents is not null))[1],
         bool_or(r.user_id = auth.uid())
  from public.product_reports r
  where auth.uid() is not null
    and r.store_id = p_store_id
    and r.reported_at > now() - interval '180 days'
  group by r.product_key
  order by max(r.reported_at) desc
  limit 100
$$;

create function public.delete_report(p_store_id text, p_product text)
returns void
language sql volatile security definer set search_path = ''
as $$
  delete from public.product_reports
  where user_id = auth.uid() and store_id = p_store_id and product_key = private.product_key(p_product)
$$;

revoke execute on function public.report_product(text, text, int), public.reports_for_product(text),
  public.reports_for_store(text), public.delete_report(text, text), private.product_key(text)
  from public, anon, authenticated;
grant execute on function public.report_product(text, text, int), public.reports_for_product(text),
  public.reports_for_store(text), public.delete_report(text, text) to authenticated;

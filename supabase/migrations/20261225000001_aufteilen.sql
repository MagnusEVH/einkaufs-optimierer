-- ============================================================================
-- Ausgaben teilen (Phase 5 Schritt B) und universelle Bons.
--
-- 1. save_purchase nimmt mehr an (rein additiv, alte Payloads gehen weiter):
--    - items[].for: ein Teilnehmer (uuid, wie bisher) ODER eine Liste von
--      1–50 verschiedenen Teilnehmern („2 von 3 zahlen das“).
--    - items[].unit ('stk','kg','g','l','ml') und items[].unit_price_mills
--      (Preis je Einheit in 1/1000 Euro, z. B. Tanken: 1,789 €/l = 1789),
--      items[].quantity jetzt bis 100000 (Liter, Gramm, Dezimalzahlen).
--    - merchant: freier Händlername (Tankstelle, Apotheke …), 1–60 Zeichen.
--      Fehlt das Feld beim Ändern (alte App), bleibt der gespeicherte Wert.
-- 2. settlements: Ausgleichszahlungen in einer Gruppe („Ben gibt Anna 12 €“).
--    Lesen direkt (nur Mitglieder), Schreiben nur über save_settlement /
--    delete_settlement. Ehemalige dürfen vorkommen (Schulden bleiben echt).
--
-- min_app_version() bleibt 2: alte Apps laden keine Gruppen-Einkäufe und
-- kennen keine Ausgleichszahlungen.
-- ============================================================================

alter table public.purchases
  add column merchant text check (char_length(merchant) between 1 and 60);

-- ----------------------------------------------------------------------------
-- Speichern (ersetzt die Fassung aus 20261202000001_ausgaben.sql)
-- ----------------------------------------------------------------------------

-- Ein Einkauf als Ganzes (anlegen oder ändern). Rückgabe: die gespeicherte Zeile.
-- p: {id, household_id?, paid_by?, bought_on, chain, store_id?, merchant?, total_cents,
--     source, weights?, shares?, split_version?, items: [...], note?}
-- items[]: {title, line_cents, quantity?, unit?, unit_price_mills?, kind,
--           product_id?, category?, for?: uuid | [uuid, ...]}
create or replace function public.save_purchase(p jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_id uuid;
  v_old public.purchases;
  v_household uuid;
  v_total integer;
  v_sum bigint := 0;
  v_item jsonb;
  v_for uuid;
  v_fors uuid[];
  v_paid uuid;
  v_weights jsonb := p -> 'weights';
  v_shares jsonb := p -> 'shares';
  v_key text;
  v_val jsonb;
  v_wsum numeric := 0;
  v_ssum bigint := 0;
  v_known uuid[] := '{}';
  v_merchant text;
  v_row public.purchases;
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'Ungültiger Einkauf' using errcode = '22023'; end if;
  if pg_column_size(p) > 65536 then raise exception 'Einkauf zu groß' using errcode = '22023'; end if;

  v_id := (p ->> 'id')::uuid;
  if v_id is null then raise exception 'Einkauf ohne ID' using errcode = '22023'; end if;
  select * into v_old from public.purchases where id = v_id for update;

  if found then
    -- Ändern: nur wer ihn sehen darf; das Buch (Gruppe/Person) bleibt
    -- coalesce: owner_user oder household_id ist immer leer, NULL darf nicht durchrutschen
    if not coalesce(v_old.owner_user = v_uid, false)
       and not coalesce(v_old.household_id in (select private.user_household_ids()), false) then
      raise exception 'Kein Zugriff auf diesen Einkauf' using errcode = '42501';
    end if;
    if v_old.deleted_at is not null then raise exception 'Einkauf ist gelöscht' using errcode = '22023'; end if;
    v_household := v_old.household_id;
  else
    v_household := nullif(p ->> 'household_id', '')::uuid;
    if v_household is not null and v_household not in (select private.user_household_ids()) then
      raise exception 'Kein Mitglied dieser Gruppe' using errcode = '42501';
    end if;
    -- Drossel: 300 neue Einkäufe pro Tag und Konto
    if (select count(*) from public.purchases where created_by = v_uid and created_at > now() - interval '1 day') >= 300 then
      raise exception 'Zu viele Einkäufe heute' using errcode = '54000';
    end if;
  end if;

  v_total := (p ->> 'total_cents')::integer;
  if v_total is null then raise exception 'Endpreis fehlt' using errcode = '22023'; end if;
  if jsonb_typeof(p -> 'items') is distinct from 'array' then raise exception 'Positionen fehlen' using errcode = '22023'; end if;
  if jsonb_array_length(p -> 'items') > 200 then raise exception 'Zu viele Positionen' using errcode = '22023'; end if;

  -- Händlername: optional, getrimmt, 1–60 Zeichen
  if p ? 'merchant' and jsonb_typeof(p -> 'merchant') not in ('string', 'null') then
    raise exception 'Ungültiger Händler' using errcode = '22023';
  end if;
  v_merchant := nullif(btrim(p ->> 'merchant'), '');
  if char_length(v_merchant) > 60 then raise exception 'Händlername zu lang' using errcode = '22023'; end if;

  -- Teilnehmer, die in diesem Einkauf schon vorkamen, bleiben erlaubt (auch Ehemalige)
  if v_old.id is not null then
    v_known := array(
      select distinct x from (
        select v_old.paid_by as x
        -- CASE statt WHERE: Postgres darf Filter in beliebiger Reihenfolge prüfen
        union all select case when jsonb_typeof(i -> 'for') = 'string' then nullif(i ->> 'for', '')::uuid end
          from jsonb_array_elements(v_old.items) i
        union all select (f #>> '{}')::uuid from jsonb_array_elements(v_old.items) i,
          jsonb_array_elements(case when jsonb_typeof(i -> 'for') = 'array' then i -> 'for' else '[]'::jsonb end) f
        union all select k::uuid from jsonb_object_keys(coalesce(v_old.shares, '{}'::jsonb)) k
        union all select k::uuid from jsonb_object_keys(coalesce(v_old.weights, '{}'::jsonb)) k
      ) s where x is not null
    );
  end if;

  for v_item in select * from jsonb_array_elements(p -> 'items') loop
    if jsonb_typeof(v_item) is distinct from 'object'
       or exists (select 1 from jsonb_object_keys(v_item) k
                  where k not in ('title', 'line_cents', 'quantity', 'unit', 'unit_price_mills',
                                  'kind', 'product_id', 'category', 'for'))
       or (v_item ? 'quantity' and (jsonb_typeof(v_item -> 'quantity') is distinct from 'number'
           or (v_item ->> 'quantity')::numeric not between 0 and 100000))
       or (v_item ? 'unit' and coalesce(v_item ->> 'unit', '') not in ('stk', 'kg', 'g', 'l', 'ml'))
       or (v_item ? 'unit_price_mills' and (jsonb_typeof(v_item -> 'unit_price_mills') is distinct from 'number'
           or (v_item ->> 'unit_price_mills')::numeric not between 0 and 100000000
           or (v_item ->> 'unit_price_mills')::numeric <> trunc((v_item ->> 'unit_price_mills')::numeric)))
       or char_length(coalesce(v_item ->> 'title', '')) not between 1 and 120
       or jsonb_typeof(v_item -> 'line_cents') is distinct from 'number'
       or coalesce(v_item ->> 'kind', '') not in ('artikel', 'pfand', 'leergut', 'rabatt', 'differenz', 'unbekannt')
       or char_length(coalesce(v_item ->> 'category', '')) > 40
       or char_length(coalesce(v_item ->> 'product_id', '')) > 80
       or (v_item ? 'for' and jsonb_typeof(v_item -> 'for') not in ('string', 'array', 'null')) then
      raise exception 'Ungültige Position' using errcode = '22023';
    end if;
    v_sum := v_sum + (v_item ->> 'line_cents')::integer;

    -- for: ein Teilnehmer oder eine Liste von 1–50 verschiedenen Teilnehmern
    if jsonb_typeof(v_item -> 'for') = 'array' then
      if jsonb_array_length(v_item -> 'for') not between 1 and 50
         or exists (select 1 from jsonb_array_elements(v_item -> 'for') f where jsonb_typeof(f) <> 'string') then
        raise exception 'Ungültige Position' using errcode = '22023';
      end if;
      v_fors := array(select (f #>> '{}')::uuid from jsonb_array_elements(v_item -> 'for') f);
      if (select count(distinct x) from unnest(v_fors) x) <> cardinality(v_fors) then
        raise exception 'Ungültige Position' using errcode = '22023';
      end if;
    else
      v_for := nullif(v_item ->> 'for', '')::uuid;
      v_fors := case when v_for is null then '{}'::uuid[] else array[v_for] end;
    end if;
    if cardinality(v_fors) > 0 then
      if v_household is null then raise exception 'Im persönlichen Buch gibt es keine Aufteilung' using errcode = '22023'; end if;
      foreach v_for in array v_fors loop
        perform private.check_participant(v_household, v_for, v_known);
      end loop;
    end if;
  end loop;
  if v_sum <> v_total then
    raise exception 'Summe der Positionen passt nicht zum Endpreis' using errcode = '22023';
  end if;

  v_paid := nullif(p ->> 'paid_by', '')::uuid;
  if v_household is null then
    if v_paid is not null or v_weights is not null and v_weights <> 'null'::jsonb
       or v_shares is not null and v_shares <> 'null'::jsonb then
      raise exception 'Im persönlichen Buch gibt es keine Aufteilung' using errcode = '22023';
    end if;
    v_weights := null;
    v_shares := null;
  else
    if v_paid is null then raise exception 'Wer hat bezahlt?' using errcode = '22023'; end if;
    perform private.check_participant(v_household, v_paid, v_known);
    if v_weights = 'null'::jsonb then v_weights := null; end if;
    if v_shares = 'null'::jsonb then v_shares := null; end if;
    if v_weights is not null then
      if jsonb_typeof(v_weights) <> 'object' then raise exception 'Ungültiger Schlüssel' using errcode = '22023'; end if;
      for v_key, v_val in select * from jsonb_each(v_weights) loop
        perform private.check_participant(v_household, v_key::uuid, v_known);
        if jsonb_typeof(v_val) <> 'number' or (v_val #>> '{}')::numeric < 0 then
          raise exception 'Ungültiger Schlüssel' using errcode = '22023';
        end if;
        v_wsum := v_wsum + (v_val #>> '{}')::numeric;
      end loop;
      if v_wsum <= 0 then raise exception 'Ungültiger Schlüssel' using errcode = '22023'; end if;
    end if;
    if v_shares is not null then
      if jsonb_typeof(v_shares) <> 'object' then raise exception 'Ungültige Anteile' using errcode = '22023'; end if;
      for v_key, v_val in select * from jsonb_each(v_shares) loop
        perform private.check_participant(v_household, v_key::uuid, v_known);
        if jsonb_typeof(v_val) <> 'number' then raise exception 'Ungültige Anteile' using errcode = '22023'; end if;
        v_ssum := v_ssum + (v_val #>> '{}')::integer;
      end loop;
      if v_ssum <> v_total then
        raise exception 'Summe der Anteile passt nicht zum Endpreis' using errcode = '22023';
      end if;
    end if;
  end if;

  insert into public.purchases as t (
    id, household_id, owner_user, paid_by, bought_on, chain, store_id, merchant, total_cents, source,
    weights, shares, split_version, items, note, created_by, updated_by
  ) values (
    v_id, v_household, case when v_household is null then v_uid end, v_paid,
    (p ->> 'bought_on')::date, p ->> 'chain', nullif(p ->> 'store_id', ''), v_merchant, v_total,
    coalesce(p ->> 'source', 'bon'), v_weights, v_shares, (p ->> 'split_version')::smallint,
    p -> 'items', nullif(p ->> 'note', ''), v_uid, v_uid
  )
  on conflict (id) do update set
    paid_by = excluded.paid_by,
    bought_on = excluded.bought_on,
    chain = excluded.chain,
    store_id = excluded.store_id,
    -- alte Apps schicken kein merchant: dann bleibt der gespeicherte Name
    merchant = case when p ? 'merchant' then excluded.merchant else t.merchant end,
    total_cents = excluded.total_cents,
    source = excluded.source,
    weights = excluded.weights,
    shares = excluded.shares,
    split_version = excluded.split_version,
    items = excluded.items,
    note = excluded.note,
    updated_by = v_uid,
    updated_at = now()
  -- Gleichzeitiges Anlegen mit derselben ID: nur im selben Buch überschreiben
  where t.household_id is not distinct from excluded.household_id
    and t.owner_user is not distinct from excluded.owner_user
  returning * into v_row;

  if v_row.id is null then raise exception 'Kein Zugriff auf diesen Einkauf' using errcode = '42501'; end if;
  return to_jsonb(v_row);
end
$$;

-- ----------------------------------------------------------------------------
-- Ausgleichszahlungen
-- ----------------------------------------------------------------------------

create table public.settlements (
  id uuid primary key, -- vom Gerät, damit erneutes Senden nichts verdoppelt
  household_id uuid not null references public.households (id) on delete cascade,
  from_participant uuid not null references public.participants (id),
  to_participant uuid not null references public.participants (id),
  amount_cents integer not null check (amount_cents between 1 and 10000000),
  settled_on date not null check (settled_on between date '2020-01-01' and date '2100-01-01'),
  note text check (char_length(note) <= 200),
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  constraint settlements_two_people check (from_participant <> to_participant)
);
create index settlements_household_idx on public.settlements (household_id, settled_on desc);
create index settlements_created_by_idx on public.settlements (created_by, created_at);

alter table public.settlements enable row level security;
revoke all on public.settlements from public, anon, authenticated;
grant select on public.settlements to authenticated;

create policy settlements_select on public.settlements for select to authenticated
  using (household_id in (select private.user_household_ids()));

-- Eine Ausgleichszahlung anlegen oder ändern. Rückgabe: die gespeicherte Zeile.
-- p: {id, household_id, from_participant, to_participant, amount_cents, settled_on, note?}
-- (created_by/created_at aus einer zurückgeschickten Zeile werden ignoriert)
create function public.save_settlement(p jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_id uuid;
  v_household uuid;
  v_from uuid;
  v_to uuid;
  v_old public.settlements;
  v_row public.settlements;
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'Ungültiger Ausgleich' using errcode = '22023'; end if;
  if pg_column_size(p) > 4096 then raise exception 'Ausgleich zu groß' using errcode = '22023'; end if;
  if exists (select 1 from jsonb_object_keys(p) k
             where k not in ('id', 'household_id', 'from_participant', 'to_participant',
                             'amount_cents', 'settled_on', 'note', 'created_by', 'created_at')) then
    raise exception 'Ungültiger Ausgleich' using errcode = '22023';
  end if;

  v_id := (p ->> 'id')::uuid;
  if v_id is null then raise exception 'Ausgleich ohne ID' using errcode = '22023'; end if;
  v_household := nullif(p ->> 'household_id', '')::uuid;
  if v_household is null or v_household not in (select private.user_household_ids()) then
    raise exception 'Kein Mitglied dieser Gruppe' using errcode = '42501';
  end if;

  select * into v_old from public.settlements where id = v_id for update;
  if found then
    if v_old.household_id <> v_household then
      raise exception 'Kein Zugriff auf diesen Ausgleich' using errcode = '42501';
    end if;
  else
    -- Drossel: 200 neue Ausgleichszahlungen pro Tag und Konto
    if (select count(*) from public.settlements where created_by = v_uid and created_at > now() - interval '1 day') >= 200 then
      raise exception 'Zu viele Ausgleichszahlungen heute' using errcode = '54000';
    end if;
  end if;

  if jsonb_typeof(p -> 'amount_cents') is distinct from 'number' then
    raise exception 'Ungültiger Betrag' using errcode = '22023';
  end if;
  v_from := nullif(p ->> 'from_participant', '')::uuid;
  v_to := nullif(p ->> 'to_participant', '')::uuid;
  if v_from is null or v_to is null then raise exception 'Wer zahlt an wen?' using errcode = '22023'; end if;
  if v_from = v_to then raise exception 'Zahler und Empfänger sind gleich' using errcode = '22023'; end if;
  -- Ehemalige dürfen vorkommen (offene Schulden bleiben echt), müssen aber zur Gruppe gehören
  perform private.check_participant(v_household, v_from, array[v_from, v_to]);
  perform private.check_participant(v_household, v_to, array[v_from, v_to]);
  if (p ->> 'amount_cents')::numeric not between 1 and 10000000
     or (p ->> 'amount_cents')::numeric <> trunc((p ->> 'amount_cents')::numeric) then
    raise exception 'Ungültiger Betrag' using errcode = '22023';
  end if;
  if char_length(p ->> 'note') > 200 then raise exception 'Notiz zu lang' using errcode = '22023'; end if;

  insert into public.settlements as t (
    id, household_id, from_participant, to_participant, amount_cents, settled_on, note, created_by
  ) values (
    v_id, v_household, v_from, v_to, (p ->> 'amount_cents')::integer, (p ->> 'settled_on')::date,
    nullif(btrim(p ->> 'note'), ''), v_uid
  )
  on conflict (id) do update set
    from_participant = excluded.from_participant,
    to_participant = excluded.to_participant,
    amount_cents = excluded.amount_cents,
    settled_on = excluded.settled_on,
    note = excluded.note
  -- Gleichzeitiges Anlegen mit derselben ID: nur in derselben Gruppe überschreiben
  where t.household_id = excluded.household_id
  returning * into v_row;

  if v_row.id is null then raise exception 'Kein Zugriff auf diesen Ausgleich' using errcode = '42501'; end if;
  return to_jsonb(v_row);
end
$$;

create function public.delete_settlement(p_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  -- Endgültig löschen; fremde IDs werden still ignoriert
  delete from public.settlements
    where id = p_id and household_id in (select private.user_household_ids());
end
$$;

revoke all on function public.save_settlement(jsonb), public.delete_settlement(uuid) from public, anon;
grant execute on function public.save_settlement(jsonb), public.delete_settlement(uuid) to authenticated;

-- Beide Handys sehen Ausgleichszahlungen sofort (Supabase prüft dabei die RLS)
alter publication supabase_realtime add table public.settlements;

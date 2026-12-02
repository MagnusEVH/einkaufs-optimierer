-- ============================================================================
-- Ausgabenbuch (Phase 5 Schritt A): Einkäufe mit Endpreis und Positionen.
--
-- Ein Einkauf gehört entweder einer Gruppe (household_id) oder einer Person
-- (owner_user, „Meine Ausgaben“). Wer nur per Gruppeneinladung kam, hat keinen
-- eigenen Haushalt, deshalb das persönliche Buch.
--
-- Teilnehmer (participants): Alle Geldspalten zeigen auf einen Teilnehmer,
-- nie direkt auf ein Konto. Verlässt jemand die Gruppe oder löscht sein Konto,
-- bleibt der Teilnehmer mit Namen stehen („Lisa (ehemaliges Mitglied)“,
-- Entscheidung Magnus 02.12.), die Beträge der anderen ändern sich nicht.
--
-- Für Schritt B (Teilen) sind die Spalten schon da: paid_by, weights,
-- shares (Cent je Teilnehmer, beim Speichern berechnet), split_version,
-- items[].for. Der Server prüft nur Summen und Zugehörigkeit; gerechnet wird
-- in der App, gespeichert wird das Ergebnis (alte Salden bleiben stabil).
--
-- Schreiben nur über save_purchase / delete_purchase (security definer).
-- Direkt auf den Tabellen: nur lesen. Rein additiv.
-- ============================================================================

create table public.participants (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  -- leer, wenn das Konto gelöscht wurde; der Name bleibt
  user_id uuid references auth.users (id) on delete set null,
  display_name text not null check (char_length(display_name) between 1 and 60),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  unique (household_id, user_id)
);
create index participants_user_idx on public.participants (user_id);

create table public.purchases (
  id uuid primary key, -- vom Gerät, damit erneutes Senden nichts verdoppelt
  household_id uuid references public.households (id) on delete cascade,
  owner_user uuid references auth.users (id) on delete cascade,
  paid_by uuid references public.participants (id),
  bought_on date not null check (bought_on between date '2020-01-01' and date '2100-01-01'),
  chain text not null check (chain ~ '^[a-z_]{2,20}$'),
  store_id text check (char_length(store_id) <= 80),
  total_cents integer not null check (total_cents between -10000000 and 10000000),
  source text not null check (source in ('bon', 'ebon', 'manuell', 'einkauf')),
  weights jsonb,
  shares jsonb,
  split_version smallint,
  items jsonb not null default '[]'::jsonb,
  note text check (char_length(note) <= 500),
  created_by uuid references auth.users (id) on delete set null,
  updated_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint purchases_one_book check ((household_id is null) <> (owner_user is null)),
  constraint purchases_personal_no_split check (
    household_id is not null or (paid_by is null and weights is null and shares is null)
  ),
  constraint purchases_items_array check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) <= 200)
);
create index purchases_owner_idx on public.purchases (owner_user, bought_on desc);
create index purchases_household_idx on public.purchases (household_id, bought_on desc);

alter table public.participants enable row level security;
alter table public.purchases enable row level security;
revoke all on public.participants, public.purchases from public, anon, authenticated;
grant select on public.participants, public.purchases to authenticated;

create policy participants_select on public.participants for select to authenticated
  using (household_id in (select private.user_household_ids()));
create policy purchases_select on public.purchases for select to authenticated
  using (
    owner_user = (select auth.uid())
    or household_id in (select private.user_household_ids())
  );

-- ----------------------------------------------------------------------------
-- Teilnehmer folgen den Mitgliedschaften
-- ----------------------------------------------------------------------------

create function private.member_joined()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_name text;
begin
  select nullif(btrim(display_name), '') into v_name from public.profiles where id = new.user_id;
  insert into public.participants (household_id, user_id, display_name)
    values (new.household_id, new.user_id, coalesce(v_name, 'Mitglied'))
  on conflict (household_id, user_id)
    do update set left_at = null, display_name = excluded.display_name;
  return new;
end
$$;

create function private.member_left()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  update public.participants set left_at = now()
    where household_id = old.household_id and user_id = old.user_id and left_at is null;
  return null;
end
$$;

-- Umbenennen im Profil gilt für aktive Teilnahmen; Ehemalige behalten den alten Namen
create function private.profile_renamed()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if nullif(btrim(new.display_name), '') is not null and new.display_name is distinct from old.display_name then
    update public.participants set display_name = btrim(new.display_name)
      where user_id = new.id and left_at is null;
  end if;
  return null;
end
$$;

create trigger household_members_participant_in after insert on public.household_members
  for each row execute function private.member_joined();
create trigger household_members_participant_out after delete on public.household_members
  for each row execute function private.member_left();
create trigger profiles_participant_name after update of display_name on public.profiles
  for each row execute function private.profile_renamed();

-- Bestehende Mitglieder übernehmen
insert into public.participants (household_id, user_id, display_name, joined_at)
  select m.household_id, m.user_id, coalesce(nullif(btrim(p.display_name), ''), 'Mitglied'), m.joined_at
  from public.household_members m left join public.profiles p on p.id = m.user_id
on conflict (household_id, user_id) do nothing;

-- ----------------------------------------------------------------------------
-- Speichern
-- ----------------------------------------------------------------------------

-- Ein Einkauf als Ganzes (anlegen oder ändern). Rückgabe: die gespeicherte Zeile.
-- p: {id, household_id?, paid_by?, bought_on, chain, store_id?, total_cents,
--     source, weights?, shares?, split_version?, items: [...], note?}
create function public.save_purchase(p jsonb)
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
  v_paid uuid;
  v_weights jsonb := p -> 'weights';
  v_shares jsonb := p -> 'shares';
  v_key text;
  v_val jsonb;
  v_wsum numeric := 0;
  v_ssum bigint := 0;
  v_known uuid[] := '{}';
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

  -- Teilnehmer, die in diesem Einkauf schon vorkamen, bleiben erlaubt (auch Ehemalige)
  if v_old.id is not null then
    v_known := array(
      select distinct x from (
        select v_old.paid_by as x
        union all select (i ->> 'for')::uuid from jsonb_array_elements(v_old.items) i where i ->> 'for' is not null
        union all select k::uuid from jsonb_object_keys(coalesce(v_old.shares, '{}'::jsonb)) k
        union all select k::uuid from jsonb_object_keys(coalesce(v_old.weights, '{}'::jsonb)) k
      ) s where x is not null
    );
  end if;

  for v_item in select * from jsonb_array_elements(p -> 'items') loop
    if jsonb_typeof(v_item) is distinct from 'object'
       or exists (select 1 from jsonb_object_keys(v_item) k
                  where k not in ('title', 'line_cents', 'quantity', 'kind', 'product_id', 'category', 'for'))
       or (v_item ? 'quantity' and (jsonb_typeof(v_item -> 'quantity') is distinct from 'number'
           or (v_item ->> 'quantity')::numeric not between 0 and 10000))
       or char_length(coalesce(v_item ->> 'title', '')) not between 1 and 120
       or jsonb_typeof(v_item -> 'line_cents') is distinct from 'number'
       or coalesce(v_item ->> 'kind', '') not in ('artikel', 'pfand', 'leergut', 'rabatt', 'differenz', 'unbekannt')
       or char_length(coalesce(v_item ->> 'category', '')) > 40
       or char_length(coalesce(v_item ->> 'product_id', '')) > 80 then
      raise exception 'Ungültige Position' using errcode = '22023';
    end if;
    v_sum := v_sum + (v_item ->> 'line_cents')::integer;
    v_for := nullif(v_item ->> 'for', '')::uuid;
    if v_for is not null then
      if v_household is null then raise exception 'Im persönlichen Buch gibt es keine Aufteilung' using errcode = '22023'; end if;
      perform private.check_participant(v_household, v_for, v_known);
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
    id, household_id, owner_user, paid_by, bought_on, chain, store_id, total_cents, source,
    weights, shares, split_version, items, note, created_by, updated_by
  ) values (
    v_id, v_household, case when v_household is null then v_uid end, v_paid,
    (p ->> 'bought_on')::date, p ->> 'chain', nullif(p ->> 'store_id', ''), v_total,
    coalesce(p ->> 'source', 'bon'), v_weights, v_shares, (p ->> 'split_version')::smallint,
    p -> 'items', nullif(p ->> 'note', ''), v_uid, v_uid
  )
  on conflict (id) do update set
    paid_by = excluded.paid_by,
    bought_on = excluded.bought_on,
    chain = excluded.chain,
    store_id = excluded.store_id,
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

-- Teilnehmer gehört zur Gruppe; neu eingetragene müssen aktiv sein.
create function private.check_participant(p_household uuid, p_participant uuid, p_known uuid[])
returns void
language plpgsql stable security definer set search_path = ''
as $$
declare
  v public.participants;
begin
  select * into v from public.participants where id = p_participant and household_id = p_household;
  if not found then raise exception 'Teilnehmer gehört nicht zur Gruppe' using errcode = '22023'; end if;
  -- Ehemalig: ausgetreten oder Konto gelöscht (dann ist user_id leer; left_at
  -- wird beim Löschen nicht sicher gesetzt, weil die Kaskaden in beliebiger
  -- Reihenfolge laufen)
  if (v.left_at is not null or v.user_id is null) and not (p_participant = any (p_known)) then
    raise exception 'Teilnehmer ist nicht mehr in der Gruppe' using errcode = '22023';
  end if;
end
$$;

create function public.delete_purchase(p_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  -- Endgültig löschen: Beträge und Positionen bleiben nicht liegen. Andere
  -- Geräte merken es beim nächsten Abgleich (Zeile fehlt auf dem Server).
  delete from public.purchases
    where id = p_id
      and (owner_user = v_uid or household_id in (select private.user_household_ids()));
end
$$;

revoke all on function public.save_purchase(jsonb), public.delete_purchase(uuid) from public, anon;
grant execute on function public.save_purchase(jsonb), public.delete_purchase(uuid) to authenticated;
revoke all on function private.member_joined(), private.member_left(), private.profile_renamed(),
  private.check_participant(uuid, uuid, uuid[]) from public, anon, authenticated;

-- Beide Handys sehen Änderungen sofort (Supabase prüft dabei die RLS)
alter publication supabase_realtime add table public.purchases;

-- ============================================================================
-- Gruppenrechte für Ausgaben (Entscheidung Magnus 25.12.).
--
-- 1. households.expense_mode: 'all' (Standard, alle dürfen alles wie bisher)
--    oder 'admins'. Nur der Gründer (role = 'owner') stellt um: set_expense_mode.
-- 2. household_members.is_admin: der Gründer macht Mitglieder zu Admins und
--    nimmt es zurück (set_member_admin). Gründer zählen immer als Admin.
-- 3. Modus 'admins': Admins dürfen jeden Einkauf der Gruppe anlegen, ändern,
--    löschen. Normale Mitglieder legen nur Einkäufe an, die sie selbst bezahlt
--    haben (paid_by = eigener Teilnehmer), und ändern/löschen nur eigene
--    (created_by), ohne paid_by auf andere zu setzen.
-- 4. Ausgleichszahlungen (unabhängig vom Modus): nur Beteiligte (Zahler oder
--    Empfänger) oder Admins legen an, ändern (alte und neue Zeile) und löschen.
--
-- Durchgesetzt per BEFORE-Trigger auf purchases und settlements, damit
-- save_purchase/save_settlement unverändert bleiben. Ohne auth.uid()
-- (Superuser, service_role, Nachträge) und bei Folgeänderungen aus
-- Fremdschlüsseln (Konto oder Gruppe gelöscht, pg_trigger_depth() > 1) wird
-- nichts geprüft.
--
-- Rein additiv: min_app_version() bleibt 2. Alte Apps lesen die neuen
-- Spalten nicht; im Modus 'admins' bekommen sie die Fehlermeldung angezeigt.
-- Lesen: households und household_members haben ein Tabellen-Select für
-- authenticated (20261126000001), die neuen Spalten sind damit für Mitglieder
-- sichtbar. Direkt schreiben bleibt gesperrt (households nur update(name)).
-- ============================================================================

alter table public.household_members
  add column is_admin boolean not null default false;

alter table public.households
  add column expense_mode text not null default 'all'
    constraint households_expense_mode_check check (expense_mode in ('all', 'admins'));

-- ----------------------------------------------------------------------------
-- Helfer
-- ----------------------------------------------------------------------------

-- Gründer oder Admin der Gruppe (aktuelles Mitglied)
create function private.is_household_admin(p_household uuid, p_user uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.household_members
    where household_id = p_household and user_id = p_user
      and (role = 'owner' or is_admin)
  )
$$;

-- ----------------------------------------------------------------------------
-- Einstellen (nur der Gründer)
-- ----------------------------------------------------------------------------

create function public.set_member_admin(p_household uuid, p_user uuid, p_admin boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_role public.household_role;
begin
  if (select auth.uid()) is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if not private.is_household_owner(p_household) then
    raise exception 'Nur der Gründer darf Admins festlegen' using errcode = '42501';
  end if;
  if p_admin is null then raise exception 'Ungültige Angabe' using errcode = '22023'; end if;
  select role into v_role from public.household_members
    where household_id = p_household and user_id = p_user for update;
  if not found then raise exception 'Kein Mitglied dieser Gruppe' using errcode = '22023'; end if;
  if v_role = 'owner' then raise exception 'Der Gründer ist immer Admin' using errcode = '22023'; end if;
  update public.household_members set is_admin = p_admin
    where household_id = p_household and user_id = p_user;
end
$$;

create function public.set_expense_mode(p_household uuid, p_mode text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if not private.is_household_owner(p_household) then
    raise exception 'Nur der Gründer darf das festlegen' using errcode = '42501';
  end if;
  if p_mode is null or p_mode not in ('all', 'admins') then
    raise exception 'Ungültiger Modus' using errcode = '22023';
  end if;
  update public.households set expense_mode = p_mode where id = p_household;
end
$$;

-- ----------------------------------------------------------------------------
-- Durchsetzen
-- ----------------------------------------------------------------------------

create function private.guard_purchase()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.purchases := case when tg_op = 'DELETE' then old else new end;
  v_mode text;
  v_me uuid;
begin
  -- Server selbst, Nachträge und Fremdschlüssel-Folgen (Konto/Gruppe gelöscht)
  if v_uid is null or pg_trigger_depth() > 1 or v_row.household_id is null then
    return v_row;
  end if;
  select expense_mode into v_mode from public.households where id = v_row.household_id;
  if v_mode is distinct from 'admins' or private.is_household_admin(v_row.household_id, v_uid) then
    return v_row;
  end if;
  select id into v_me from public.participants
    where household_id = v_row.household_id and user_id = v_uid;

  if tg_op = 'INSERT' then
    -- save_purchase ändert per insert … on conflict: dann feuert erst dieser
    -- Trigger, danach der UPDATE-Zweig. Gibt es die ID schon, prüft der.
    if exists (select 1 from public.purchases where id = new.id) then
      return new;
    end if;
    if new.paid_by is distinct from v_me or v_me is null then
      raise exception 'Nur Admins dürfen in dieser Gruppe eintragen, dass jemand anderes bezahlt hat' using errcode = '42501';
    end if;
  elsif tg_op = 'UPDATE' then
    if old.created_by is distinct from v_uid then
      raise exception 'Nur Admins dürfen in dieser Gruppe fremde Einkäufe ändern' using errcode = '42501';
    end if;
    if new.paid_by is distinct from v_me or v_me is null then
      raise exception 'Nur Admins dürfen in dieser Gruppe eintragen, dass jemand anderes bezahlt hat' using errcode = '42501';
    end if;
  else
    if old.created_by is distinct from v_uid then
      raise exception 'Nur Admins dürfen in dieser Gruppe fremde Einkäufe löschen' using errcode = '42501';
    end if;
  end if;
  return v_row;
end
$$;

create function private.guard_settlement()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.settlements := case when tg_op = 'DELETE' then old else new end;
  v_me uuid;
begin
  if v_uid is null or pg_trigger_depth() > 1 then
    return v_row;
  end if;
  -- Gruppe schon weg (Löschen läuft gerade): nichts zu prüfen
  if not exists (select 1 from public.households where id = v_row.household_id) then
    return v_row;
  end if;
  if private.is_household_admin(v_row.household_id, v_uid) then
    return v_row;
  end if;
  select id into v_me from public.participants
    where household_id = v_row.household_id and user_id = v_uid;
  if v_me is null
     or (tg_op in ('INSERT', 'UPDATE') and v_me not in (new.from_participant, new.to_participant))
     or (tg_op in ('UPDATE', 'DELETE') and v_me not in (old.from_participant, old.to_participant)) then
    raise exception 'Nur Beteiligte oder Admins dürfen Ausgleiche ändern' using errcode = '42501';
  end if;
  return v_row;
end
$$;

create trigger purchases_guard before insert or update or delete on public.purchases
  for each row execute function private.guard_purchase();
create trigger settlements_guard before insert or update or delete on public.settlements
  for each row execute function private.guard_settlement();

-- ----------------------------------------------------------------------------
-- Ausführrechte
-- ----------------------------------------------------------------------------

revoke all on function private.is_household_admin(uuid, uuid), private.guard_purchase(),
  private.guard_settlement() from public, anon, authenticated;
revoke all on function public.set_member_admin(uuid, uuid, boolean), public.set_expense_mode(uuid, text)
  from public, anon;
grant execute on function public.set_member_admin(uuid, uuid, boolean), public.set_expense_mode(uuid, text)
  to authenticated;

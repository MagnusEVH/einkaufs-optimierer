-- ============================================================================
-- Einladen in die App (Wunsch 28.11.): Jedes Konto kann Leute in die App
-- einladen, nicht nur in eine Gruppe. Eine App-Einladung hat keinen Haushalt;
-- wer sich damit registriert, bekommt nach der Bestätigung einen eigenen
-- Haushalt (wie über die Allowlist). Gruppen-Einladungen bleiben wie bisher.
--
-- check_invitation sagt jetzt auch, welche Art es ist und wer einlädt
-- (Benutzername), damit die App "Magnus lädt dich ein" zeigen kann.
-- Rein additiv: alte App-Versionen erstellen weiter nur Gruppen-Einladungen.
-- ============================================================================

alter table public.invitations alter column household_id drop not null;

-- Eigene App-Einladungen sehen (zum Widerrufen); Gruppen-Einladungen sehen Owner
create policy invitations_select_own_app on public.invitations for select to authenticated
  using (household_id is null and created_by = (select auth.uid()));

-- Neuer Code: 64 Bit Zufall, Format XXXX-XXXX-XXXX-XXXX
create function private.new_invite_code()
returns text
language plpgsql volatile set search_path = ''
as $$
declare
  v_hex text := upper(replace(gen_random_uuid()::text, '-', ''));
begin
  -- Version- (Stelle 13) und Variant-Nibble (Stelle 17) auslassen
  v_hex := substr(v_hex, 1, 12) || substr(v_hex, 14, 3) || substr(v_hex, 18, 1);
  return substr(v_hex, 1, 4) || '-' || substr(v_hex, 5, 4) || '-' || substr(v_hex, 9, 4) || '-' || substr(v_hex, 13, 4);
end
$$;

-- Einladung in die App: für eine Person, 7 Tage. Höchstens 10 pro Tag und Konto.
create function public.create_app_invitation()
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text := private.new_invite_code();
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if (select count(*) from public.invitations
      where created_by = v_uid and household_id is null and created_at > now() - interval '1 day') >= 10 then
    raise exception 'too many invitations' using errcode = 'P0001';
  end if;
  insert into public.invitations (household_id, code_hash, created_by, max_uses, role)
    values (null, private.code_hash(v_code), v_uid, 1, 'owner');
  return v_code;
end
$$;

-- Eigener Haushalt für ein neues Konto (Allowlist oder App-Einladung)
create function private.create_own_household(p_user uuid)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_name text;
  v_household uuid;
begin
  select display_name into v_name from public.profiles where id = p_user;
  insert into public.households (name, created_by)
    values (case when coalesce(trim(v_name), '') = '' then 'Mein Haushalt' else left('Haushalt ' || trim(v_name), 60) end, p_user)
    returning id into v_household;
  insert into public.household_members (household_id, user_id, role) values (v_household, p_user, 'owner');
  return v_household;
end
$$;

create or replace function private.join_after_confirmation(p_user auth.users)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_inv public.invitations;
  v_household uuid;
begin
  if exists (select 1 from public.household_members where user_id = p_user.id) then
    return;
  end if;
  select * into v_inv from public.invitations
    where id = (select invitation_id from private.pending_invitations where user_id = p_user.id)
      and revoked_at is null and expires_at > now() and used_count < max_uses
    for update;
  if v_inv.id is not null then
    update public.invitations set used_count = used_count + 1 where id = v_inv.id;
    if v_inv.household_id is null then
      v_household := private.create_own_household(p_user.id); -- App-Einladung
    else
      insert into public.household_members (household_id, user_id, role)
        values (v_inv.household_id, p_user.id, v_inv.role);
      v_household := v_inv.household_id;
    end if;
  elsif exists (select 1 from private.signup_allowlist where email = lower(p_user.email)) then
    v_household := private.create_own_household(p_user.id);
  else
    return; -- Einladung inzwischen ungültig: später per accept_invitation beitreten
  end if;
  update public.profiles set last_household_id = v_household where id = p_user.id;
  delete from private.pending_invitations where user_id = p_user.id;
end
$$;

-- Mit Konto einlösen geht nur für Gruppen-Einladungen
create or replace function public.accept_invitation(p_code text)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_inv public.invitations;
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if (select count(*) from private.invite_attempts
      where user_id = v_uid and attempted_at > now() - interval '1 hour') >= 10 then
    raise exception 'too many attempts' using errcode = 'P0001';
  end if;
  delete from private.invite_attempts where attempted_at < now() - interval '1 day';
  v_inv := private.find_invitation(p_code);
  if v_inv.id is null then
    -- kein raise: der Fehlversuch muss gespeichert bleiben (raise rollt zurück)
    insert into private.invite_attempts (user_id) values (v_uid);
    return null;
  end if;
  if v_inv.household_id is null then
    raise exception 'app invitation' using errcode = 'P0001', hint = 'Einladung in die App, nicht in eine Gruppe';
  end if;
  if exists (select 1 from public.household_members where household_id = v_inv.household_id and user_id = v_uid) then
    return v_inv.household_id; -- schon Mitglied, Code nicht verbrauchen
  end if;
  insert into public.household_members (household_id, user_id, role) values (v_inv.household_id, v_uid, v_inv.role);
  update public.invitations set used_count = used_count + 1 where id = v_inv.id;
  return v_inv.household_id;
end
$$;

-- Vorab prüfen: Art (app/group), Gruppe, Rolle, wer einlädt
create or replace function public.check_invitation(p_code text)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_inv public.invitations;
  v_household text;
  v_from text;
begin
  if (select count(*) from private.invite_checks where attempted_at > now() - interval '1 hour') >= 300 then
    raise exception 'too many attempts' using errcode = 'P0001';
  end if;
  select * into v_inv from public.invitations i
  where i.code_hash = private.code_hash(p_code)
    and i.revoked_at is null and i.expires_at > now() and i.used_count < i.max_uses;
  if v_inv.id is null then
    -- kein raise: der Fehlversuch muss gespeichert bleiben (raise rollt zurück)
    delete from private.invite_checks where attempted_at < now() - interval '1 day';
    insert into private.invite_checks default values;
    return null;
  end if;
  select name into v_household from public.households where id = v_inv.household_id;
  select nullif(trim(display_name), '') into v_from from public.profiles where id = v_inv.created_by;
  return jsonb_build_object(
    'kind', case when v_inv.household_id is null then 'app' else 'group' end,
    'household', v_household,
    'role', v_inv.role,
    'from', v_from);
end
$$;

revoke all on function public.create_app_invitation(), private.new_invite_code(),
  private.create_own_household(uuid) from public, anon, authenticated;
grant execute on function public.create_app_invitation() to authenticated;

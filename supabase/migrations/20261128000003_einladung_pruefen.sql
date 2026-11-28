-- ============================================================================
-- Einladungscode schon vor dem Registrieren prüfen (Wunsch 28.11.): Der Link
-- aus der Einladung trägt den Code ein, die App zeigt sofort "Einladung zu
-- Familie" oder "Code ungültig". Danach nur noch E-Mail und Passwort.
--
-- Auch ohne Konto aufrufbar (anon). Verrät nur den Namen des Haushalts und die
-- Rolle, und nur mit einem gültigen Code (64 Bit Zufall, nicht zu erraten).
-- Zusätzlich gedrosselt: höchstens 300 Fehlversuche pro Stunde insgesamt.
-- Verbraucht den Code nicht. Rein additiv.
-- ============================================================================

create table private.invite_checks (
  attempted_at timestamptz not null default now()
);
create index invite_checks_at_idx on private.invite_checks (attempted_at);

create function public.check_invitation(p_code text)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_household text;
  v_role public.household_role;
begin
  if (select count(*) from private.invite_checks where attempted_at > now() - interval '1 hour') >= 300 then
    raise exception 'too many attempts' using errcode = 'P0001';
  end if;
  select h.name, i.role into v_household, v_role
  from public.invitations i
  join public.households h on h.id = i.household_id
  where i.code_hash = private.code_hash(p_code)
    and i.revoked_at is null and i.expires_at > now() and i.used_count < i.max_uses;
  if v_household is null then
    -- kein raise: der Fehlversuch muss gespeichert bleiben (raise rollt zurück)
    delete from private.invite_checks where attempted_at < now() - interval '1 day';
    insert into private.invite_checks default values;
    return null;
  end if;
  return jsonb_build_object('household', v_household, 'role', v_role);
end
$$;

revoke all on function public.check_invitation(text) from public, anon, authenticated;
grant execute on function public.check_invitation(text) to anon, authenticated;

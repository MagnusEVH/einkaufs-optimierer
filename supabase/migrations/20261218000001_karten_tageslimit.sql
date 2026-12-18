-- ============================================================================
-- Tageslimit für Kartenabfragen (V55, Wunsch 18.12.): Ein Konto darf das
-- kostenlose OpenRouteService-Kontingent nicht allein aufbrauchen.
--
-- Gezählt wird nur in der Edge Function supabase/functions/wegplaner, und zwar
-- VOR dem ORS-Aufruf (auch fehlgeschlagene Aufrufe zählen, sonst ließe sich
-- das Limit durch Abbrüche umgehen). Die Grenzen stehen in der Funktion.
--
-- Sicherheit:
--   * Tabelle mit RLS und ohne Policy: Konten und anon sehen und ändern nichts.
--   * use_map_quota ist nur für service_role ausführbar. Ein Konto kann sich
--     also weder Kontingent gutschreiben noch das Konto anderer belasten.
--   * Der Tag läuft nach UTC, wie die Tageskontingente bei ORS.
--   * Gesamtgrenze und Konto-Grenze werden unter einer Sperre je Art und Tag
--     geprüft, gleichzeitige Aufrufe zählen also nicht doppelt durch.
-- Rein additiv.
-- ============================================================================

create table public.map_api_usage (
  day date not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('geocode', 'matrix')),
  calls int not null default 0 check (calls >= 0),
  primary key (day, kind, user_id)
);

alter table public.map_api_usage enable row level security;
revoke all on public.map_api_usage from public, anon, authenticated;

-- Ergebnis: { ok, reason ('user' | 'total' | null), used, limit }
create function public.use_map_quota(p_user uuid, p_kind text, p_user_limit int, p_total_limit int)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  d date := (now() at time zone 'utc')::date;
  total int;
  used int;
begin
  if p_user is null or p_kind is null or p_kind not in ('geocode', 'matrix') then
    raise exception 'invalid quota request' using errcode = '22023';
  end if;
  if p_user_limit is null or p_user_limit < 0 or p_total_limit is null or p_total_limit < 0 then
    raise exception 'invalid quota limits' using errcode = '22023';
  end if;

  -- eine Sperre je Art und Tag: Gesamtzahl und Konto-Zähler passen zusammen
  perform pg_advisory_xact_lock(hashtext('map_quota:' || p_kind || ':' || d::text));

  select coalesce(sum(u.calls), 0) into total
    from public.map_api_usage u where u.day = d and u.kind = p_kind;
  select u.calls into used
    from public.map_api_usage u where u.day = d and u.kind = p_kind and u.user_id = p_user;
  used := coalesce(used, 0);

  if used >= p_user_limit then
    return jsonb_build_object('ok', false, 'reason', 'user', 'used', used, 'limit', p_user_limit);
  end if;
  if total >= p_total_limit then
    return jsonb_build_object('ok', false, 'reason', 'total', 'used', used, 'limit', p_user_limit);
  end if;

  insert into public.map_api_usage as u (day, kind, user_id, calls)
    values (d, p_kind, p_user, 1)
    on conflict (day, kind, user_id) do update set calls = u.calls + 1
    returning u.calls into used;

  -- Aufräumen: nur die letzten 30 Tage behalten
  delete from public.map_api_usage u where u.day < d - 30;

  return jsonb_build_object('ok', true, 'reason', null, 'used', used, 'limit', p_user_limit);
end
$$;

revoke execute on function public.use_map_quota(uuid, text, int, int) from public, anon, authenticated;
grant execute on function public.use_map_quota(uuid, text, int, int) to service_role;

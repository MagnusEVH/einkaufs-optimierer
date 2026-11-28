-- ============================================================================
-- Nutzungsdaten für das Entwickler-Dashboard: Ereignisse wie "Bildschirm
-- geöffnet", "Konto angelegt", "erster Artikel". Daraus: Trichter, Pfade
-- (Sankey), Abbrüche.
--
-- Datenschutz: nur in diesem Projekt (kein Drittanbieter), keine Cookies,
-- keine IP-Adressen, keine Freitexte (Artikelnamen) in den Ereignissen.
-- Gerät = zufällige ID (install_id), Sitzung = zufällige ID pro App-Start.
-- Angemeldet: user_id. Konto löschen löscht auch seine Ereignisse.
-- Abschaltbar in der App (Profil). Ältere Ereignisse als 180 Tage fallen weg.
--
-- Schreiben nur über track_events (gedrosselt), Lesen nur für Admins über
-- die admin_*-Funktionen. Die Tabelle selbst ist für niemanden direkt offen.
-- ============================================================================

create table public.app_events (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  install_id uuid not null,
  session_id uuid not null,
  user_id uuid references auth.users (id) on delete cascade,
  name text not null check (name ~ '^[a-z][a-z0-9_]{1,39}$'),
  screen text check (char_length(screen) <= 40),
  props jsonb not null default '{}'::jsonb check (jsonb_typeof(props) = 'object' and pg_column_size(props) <= 1024),
  app_version text check (char_length(app_version) <= 40),
  platform text check (char_length(platform) <= 20)
);
create index app_events_at_idx on public.app_events (at);
create index app_events_install_idx on public.app_events (install_id, at);
create index app_events_session_idx on public.app_events (session_id, at);
create index app_events_name_idx on public.app_events (name, at);

alter table public.app_events enable row level security;
revoke all on public.app_events from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- Einliefern: ein Stapel (höchstens 50) von einem Gerät. Zeitpunkt vom Gerät,
-- aber höchstens einen Tag zurück und nie in der Zukunft. Drossel pro Gerät.
-- ----------------------------------------------------------------------------
create function public.track_events(p_events jsonb)
returns int
language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_install uuid;
  v_count int;
begin
  if jsonb_typeof(p_events) <> 'array' or jsonb_array_length(p_events) = 0 then
    return 0;
  end if;
  if jsonb_array_length(p_events) > 50 then
    raise exception 'too many events' using errcode = '22023';
  end if;
  v_install := (p_events -> 0 ->> 'install_id')::uuid;
  if (select count(*) from public.app_events
      where install_id = v_install and at > now() - interval '1 hour') >= 600 then
    return 0;
  end if;
  insert into public.app_events (at, install_id, session_id, user_id, name, screen, props, app_version, platform)
  select least(now(), greatest(now() - interval '1 day', coalesce((e ->> 'at')::timestamptz, now()))),
         v_install,
         (e ->> 'session_id')::uuid,
         auth.uid(),
         e ->> 'name',
         nullif(e ->> 'screen', ''),
         coalesce(e -> 'props', '{}'::jsonb),
         e ->> 'app_version',
         e ->> 'platform'
  from jsonb_array_elements(p_events) e
  where (e ->> 'install_id')::uuid = v_install;
  get diagnostics v_count = row_count;
  return v_count;
end
$$;

-- ----------------------------------------------------------------------------
-- Auswertungen (nur Admins)
-- ----------------------------------------------------------------------------

-- Überblick: Zahlen aus admin_stats plus Nutzung der letzten Tage.
-- Räumt dabei Ereignisse älter als 180 Tage weg.
create function public.admin_overview(p_days int default 30)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  v_since timestamptz := now() - make_interval(days => greatest(1, least(p_days, 180)));
begin
  if not private.is_admin() then
    raise exception 'admins only' using errcode = '42501';
  end if;
  delete from public.app_events where at < now() - interval '180 days';
  return public.admin_stats() || jsonb_build_object(
    'devices_1d', (select count(distinct install_id) from public.app_events where at > now() - interval '1 day'),
    'devices_7d', (select count(distinct install_id) from public.app_events where at > now() - interval '7 days'),
    'devices_30d', (select count(distinct install_id) from public.app_events where at > now() - interval '30 days'),
    'users_1d', (select count(distinct user_id) from public.app_events where at > now() - interval '1 day'),
    'users_7d', (select count(distinct user_id) from public.app_events where at > now() - interval '7 days'),
    'sessions_7d', (select count(distinct session_id) from public.app_events where at > now() - interval '7 days'),
    'events_24h', (select count(*) from public.app_events where at > now() - interval '1 day'),
    'events_total', (select count(*) from public.app_events),
    'by_day', coalesce((
      select jsonb_agg(jsonb_build_object('day', d, 'events', ev, 'devices', dev, 'sessions', ses) order by d)
      from (select date_trunc('day', at)::date as d, count(*) as ev, count(distinct install_id) as dev,
                   count(distinct session_id) as ses
            from public.app_events where at >= v_since group by 1) x), '[]'::jsonb),
    'top_events', coalesce((
      select jsonb_agg(jsonb_build_object('name', name, 'count', c) order by c desc)
      from (select name, count(*) as c from public.app_events where at >= v_since
            group by name order by c desc limit 25) x), '[]'::jsonb),
    'platforms', coalesce((
      select jsonb_agg(jsonb_build_object('platform', platform, 'devices', c) order by c desc)
      from (select coalesce(platform, '?') as platform, count(distinct install_id) as c
            from public.app_events where at >= v_since group by 1) x), '[]'::jsonb)
  );
end
$$;

-- Trichter: Wie viele Geräte erreichen die Schritte in dieser Reihenfolge
-- (jeder Schritt nach dem vorigen)? Mit mittlerer Dauer seit dem Schritt davor.
-- Ein Schritt ist ein Ereignisname oder "name:bildschirm" (z. B. screen_view:start).
create function public.admin_funnel(p_steps text[], p_since timestamptz default now() - interval '30 days')
returns table (step int, name text, devices bigint, median_seconds numeric)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'admins only' using errcode = '42501';
  end if;
  return query
  with recursive f (step, install_id, at, prev_at) as (
    select 1, e.install_id, min(e.at), null::timestamptz
    from public.app_events e
    where e.name = split_part(p_steps[1], ':', 1)
      and (position(':' in p_steps[1]) = 0 or e.screen = split_part(p_steps[1], ':', 2))
      and e.at >= p_since
    group by e.install_id
    union all
    select f.step + 1, f.install_id, x.at, f.at
    from f
    join lateral (
      select min(e.at) as at from public.app_events e
      where e.install_id = f.install_id
        and e.name = split_part(p_steps[f.step + 1], ':', 1)
        and (position(':' in p_steps[f.step + 1]) = 0 or e.screen = split_part(p_steps[f.step + 1], ':', 2))
        and e.at >= f.at
    ) x on x.at is not null
    where f.step < array_length(p_steps, 1)
  )
  select s.i, p_steps[s.i], count(f.install_id),
         round(percentile_cont(0.5) within group (order by extract(epoch from f.at - f.prev_at))::numeric, 1)
  from generate_series(1, array_length(p_steps, 1)) s(i)
  left join f on f.step = s.i
  group by s.i
  order by s.i;
end
$$;

-- Pfade für das Sankey-Diagramm: Bildschirmwechsel je Sitzung, Schritt für
-- Schritt (gleiche Bildschirme hintereinander zählen einmal). Endet eine
-- Sitzung vor dem letzten Schritt, geht der Pfad nach "Ende" (= Abbruch).
create function public.admin_paths(p_since timestamptz default now() - interval '30 days', p_max_steps int default 6)
returns table (source text, target text, sessions bigint)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'admins only' using errcode = '42501';
  end if;
  return query
  with v as (
    select e.session_id, e.screen, e.at, e.id,
           lag(e.screen) over (partition by e.session_id order by e.at, e.id) as prev
    from public.app_events e
    where e.name = 'screen_view' and e.at >= p_since and e.screen is not null
  ), d as (
    select v.session_id, v.screen,
           row_number() over (partition by v.session_id order by v.at, v.id) as n
    from v where v.prev is distinct from v.screen
  ), s as (
    select d.session_id, d.n, d.screen,
           lead(d.screen) over (partition by d.session_id order by d.n) as nxt
    from d
  )
  select s.n || '. ' || s.screen,
         (s.n + 1) || '. ' || coalesce(s.nxt, 'Ende'),
         count(*)
  from s
  where s.n < greatest(2, least(p_max_steps, 12))
  group by 1, 2;
end
$$;

-- Letzte Ereignisse zum Durchsehen. Gerät und Konto nur gekürzt.
create function public.admin_recent_events(p_limit int default 200, p_name text default null)
returns table (at timestamptz, name text, screen text, props jsonb, platform text, app_version text,
               device text, signed_in boolean)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'admins only' using errcode = '42501';
  end if;
  return query
  select e.at, e.name, e.screen, e.props, e.platform, e.app_version,
         left(e.install_id::text, 8), e.user_id is not null
  from public.app_events e
  where p_name is null or e.name = p_name
  order by e.at desc, e.id desc
  limit greatest(1, least(p_limit, 1000));
end
$$;

revoke all on function public.track_events(jsonb), public.admin_overview(int),
  public.admin_funnel(text[], timestamptz), public.admin_paths(timestamptz, int),
  public.admin_recent_events(int, text) from public, anon, authenticated;
grant execute on function public.track_events(jsonb) to anon, authenticated;
grant execute on function public.admin_overview(int), public.admin_funnel(text[], timestamptz),
  public.admin_paths(timestamptz, int), public.admin_recent_events(int, text) to authenticated;

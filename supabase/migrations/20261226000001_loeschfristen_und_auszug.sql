-- ============================================================================
-- Löschfristen nach Zeitplan und Datenauszug (additiv)
--
-- 1. private.cleanup_old_data(): löscht alles, dessen Frist abgelaufen ist.
--    Bisher passierte das nur nebenbei (Dashboard, Bon-Eingang, Teilen).
--    Läuft täglich über pg_cron, wo es das gibt (Supabase ja, PGlite nein).
-- 2. public.my_data_export(): alles, was der Server zum eigenen Konto kennt,
--    als JSON (Auskunft, Art. 15 und 20 DSGVO). Nur für sich selbst.
-- ============================================================================

create or replace function private.cleanup_old_data()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb := '{}'::jsonb;
  n int;
begin
  delete from public.app_events where at < now() - interval '180 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('app_events', n);

  delete from public.receipt_inbox where received_at < now() - interval '30 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('receipt_inbox', n);

  delete from public.community_prices where observed_on < current_date - 90;
  get diagnostics n = row_count; r := r || jsonb_build_object('community_prices', n);

  -- „Gibt's hier“ wird nach 180 Tagen nicht mehr angezeigt
  delete from public.product_reports where reported_at < now() - interval '180 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('product_reports', n);

  delete from public.map_api_usage where day < current_date - 30;
  get diagnostics n = row_count; r := r || jsonb_build_object('map_api_usage', n);

  -- Vom Nutzer Gelöschtes bleibt 90 Tage als Merkposten, damit Geräte, die
  -- lange offline waren, es nicht wieder anlegen. Danach endgültig weg.
  delete from public.purchases where deleted_at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('purchases', n);
  delete from public.shopping_items where deleted_at < now() - interval '90 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('shopping_items', n);

  return r;
end
$$;
revoke all on function private.cleanup_old_data() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    -- gleicher Name ersetzt den bestehenden Auftrag
    perform cron.schedule('korbi-loeschfristen', '15 3 * * *', 'select private.cleanup_old_data()');
  end if;
end
$$;

create or replace function public.my_data_export()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  mine uuid[];
begin
  if uid is null then
    raise exception 'Nicht angemeldet' using errcode = '42501';
  end if;
  select coalesce(array_agg(m.household_id), '{}') into mine
  from public.household_members m where m.user_id = uid;

  return jsonb_build_object(
    'konto', (select jsonb_build_object('email', u.email, 'angelegt_am', u.created_at) from auth.users u where u.id = uid),
    'profil', (select to_jsonb(p) from public.profiles p where p.id = uid),
    'gruppen', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', h.id, 'name', h.name, 'rolle', m.role, 'admin', m.is_admin, 'dabei_seit', m.joined_at) order by m.joined_at), '[]')
      from public.household_members m join public.households h on h.id = m.household_id where m.user_id = uid),
    'einkaufsliste', (select coalesce(jsonb_agg(to_jsonb(i) order by i.created_at), '[]')
      from public.shopping_items i where i.household_id = any (mine) and i.deleted_at is null),
    'ausgaben', (select coalesce(jsonb_agg(to_jsonb(e) order by e.bought_on), '[]')
      from public.purchases e where (e.owner_user = uid or e.household_id = any (mine)) and e.deleted_at is null),
    'teilnehmer', (select coalesce(jsonb_agg(to_jsonb(t)), '[]')
      from public.participants t where t.household_id = any (mine) or t.user_id = uid),
    'ausgleiche', (select coalesce(jsonb_agg(to_jsonb(s) order by s.settled_on), '[]')
      from public.settlements s where s.household_id = any (mine)),
    'gemerkte_angebote', (select coalesce(jsonb_agg(to_jsonb(w) order by w.created_at), '[]')
      from public.offer_watches w where w.user_id = uid),
    'meldungen', (select coalesce(jsonb_agg(to_jsonb(r) order by r.reported_at), '[]')
      from public.product_reports r where r.user_id = uid),
    'preise_teilen_seit', (select c.consented_at from public.price_sharing_consent c where c.user_id = uid),
    'geteilte_preise', (select coalesce(jsonb_agg(to_jsonb(c) order by c.observed_on), '[]')
      from public.community_prices c where c.user_id = uid),
    'bon_postfach', (select coalesce(jsonb_agg(jsonb_build_object(
        'eingang', b.received_at, 'betreff', b.subject, 'datei', b.filename) order by b.received_at), '[]')
      from public.receipt_inbox b where b.user_id = uid),
    'karten_anfragen', (select coalesce(jsonb_agg(jsonb_build_object('tag', k.day, 'art', k.kind, 'anzahl', k.calls) order by k.day), '[]')
      from public.map_api_usage k where k.user_id = uid),
    'nutzungsdaten', (select coalesce(jsonb_agg(to_jsonb(v) order by v.at), '[]')
      from public.app_events v where v.user_id = uid)
  );
end
$$;
revoke all on function public.my_data_export() from public, anon;
grant execute on function public.my_data_export() to authenticated;

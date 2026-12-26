-- ============================================================================
-- Löschfristen auch für Protokolle mit Kontobezug (additiv)
-- Ersetzt private.cleanup_old_data() aus 20261226000001 und ergänzt
-- offer_melder_runs (30 Tage) und invite_attempts (1 Tag).
-- Der Zeitplan (pg_cron) ruft die Funktion über den Namen auf und bleibt.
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

  -- Protokoll der Angebotssuchen (wer, wann) dient nur der Drossel je Stunde/Tag
  delete from public.offer_melder_runs where at < now() - interval '30 days';
  get diagnostics n = row_count; r := r || jsonb_build_object('offer_melder_runs', n);
  -- Fehlversuche beim Einlösen: bisher nur beim nächsten Versuch gelöscht
  delete from private.invite_attempts where attempted_at < now() - interval '1 day';
  get diagnostics n = row_count; r := r || jsonb_build_object('invite_attempts', n);

  return r;
end
$$;
revoke all on function private.cleanup_old_data() from public, anon, authenticated;

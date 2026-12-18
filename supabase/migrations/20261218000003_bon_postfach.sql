-- Bon-Postfach: eBons (PDF) per Mail-Weiterleitung ins eigene Konto.
--
-- Jedes Konto bekommt einen geheimen Postfach-Code. Eine weitergeleitete Mail an
-- die Import-Adresse mit diesem Code (z. B. projekt+CODE@…) landet über die
-- Funktion `bon-eingang` hier. Gespeichert wird nur das PDF, nicht die Mail.
-- Gelesen und ausgewertet wird es in der App (bon.html, wie beim Hochladen);
-- danach löscht die App die Zeile. Was liegen bleibt, ist nach 30 Tagen weg.

-- Postfach-Code je Konto (48 Bit Zufall, neu erzeugbar)
create table public.receipt_inbox_codes (
  user_id uuid primary key references auth.users (id) on delete cascade,
  code text not null unique check (code ~ '^[a-f0-9]{12}$'),
  created_at timestamptz not null default now()
);

alter table public.receipt_inbox_codes enable row level security;
revoke all on public.receipt_inbox_codes from public, anon, authenticated;
grant select on public.receipt_inbox_codes to authenticated;
create policy receipt_inbox_codes_own on public.receipt_inbox_codes
  for select to authenticated using (user_id = auth.uid());

-- Eingegangene eBons
create table public.receipt_inbox (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  received_at timestamptz not null default now(),
  subject text check (char_length(subject) <= 200),
  filename text check (char_length(filename) <= 200),
  -- PDF als Base64, höchstens etwa 2 MB
  pdf_base64 text not null check (char_length(pdf_base64) between 8 and 2800000)
);

create index receipt_inbox_user on public.receipt_inbox (user_id, received_at);

alter table public.receipt_inbox enable row level security;
revoke all on public.receipt_inbox from public, anon, authenticated;
grant select, delete on public.receipt_inbox to authenticated;
create policy receipt_inbox_read_own on public.receipt_inbox
  for select to authenticated using (user_id = auth.uid());
create policy receipt_inbox_delete_own on public.receipt_inbox
  for delete to authenticated using (user_id = auth.uid());

-- Eigener Code: vorhandenen liefern oder anlegen. renew = true erzeugt einen
-- neuen (der alte gilt dann nicht mehr, z. B. wenn er weitergegeben wurde).
create or replace function public.my_receipt_inbox_code(renew boolean default false)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
  result text;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if not renew then
    select code into result from public.receipt_inbox_codes where user_id = uid;
    if result is not null then
      return result;
    end if;
  end if;
  result := substr(replace(gen_random_uuid()::text, '-', ''), 1, 12);
  insert into public.receipt_inbox_codes (user_id, code) values (uid, result)
    on conflict (user_id) do update set code = excluded.code, created_at = now();
  return result;
end;
$$;

revoke execute on function public.my_receipt_inbox_code(boolean) from public, anon;
grant execute on function public.my_receipt_inbox_code(boolean) to authenticated;

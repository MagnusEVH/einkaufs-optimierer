// RLS-Tests für Konten und Haushalte. Echter Postgres (PGlite), Supabase-Teile
// nachgebaut in supabase_shim.sql. Start: cd supabase/tests && npm ci && npm test
//
// Szenario: Magnus (Allowlist, Admin), Mama (per Einladung in "Eltern"),
// Fremder (eigener Haushalt "Fremd"), anonyme Aufrufe.
// Nicht abgedeckt (eine Verbindung): gleichzeitige Transaktionen.

import { PGlite } from '@electric-sql/pglite';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const migrations = join(here, '..', 'migrations');

const db = new PGlite();
await db.exec(readFileSync(join(here, 'supabase_shim.sql'), 'utf8'));
for (const f of readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort()) {
  await db.exec(readFileSync(join(migrations, f), 'utf8'));
}

// --- Helfer -----------------------------------------------------------------
async function asSuper() {
  await db.exec(`reset role; select set_config('request.jwt.claim.sub', '', false);`);
}
async function as(user) {
  await asSuper();
  await db.exec(`set role authenticated; select set_config('request.jwt.claim.sub', '${user}', false);`);
}
async function asAnon() {
  await asSuper();
  await db.exec(`set role anon;`);
}
async function asAuthAdmin() {
  await asSuper();
  await db.exec(`set role supabase_auth_admin;`);
}
async function q(sql, params) {
  return (await db.query(sql, params)).rows;
}
async function one(sql, params) {
  return (await q(sql, params))[0];
}
async function fails(sql, params, pattern, label) {
  let error = null;
  try {
    await db.query(sql, params);
  } catch (e) {
    error = e;
  }
  assert.ok(error, `sollte scheitern: ${label}`);
  if (pattern) assert.match(error.message, pattern, label);
}
// Registrierung wie GoTrue (Rolle supabase_auth_admin). confirmed = E-Mail bestätigt.
async function signUp(email, meta = {}, { confirmed = true } = {}) {
  await asAuthAdmin();
  const row = await one(
    `insert into auth.users (email, raw_user_meta_data, email_confirmed_at)
     values ($1, $2, case when $3 then now() end) returning id`,
    [email, meta, confirmed],
  );
  await asSuper();
  return row.id;
}
async function confirm(user) {
  await asAuthAdmin();
  await db.query(`update auth.users set email_confirmed_at = now() where id = $1`, [user]);
  await asSuper();
}
async function newCode(owner, household, maxUses = 1) {
  await as(owner);
  return (await one(`select public.create_invitation($1, $2) as code`, [household, maxUses])).code;
}
let passed = 0;
async function test(name, fn) {
  await fn();
  await asSuper();
  passed++;
  console.log(`  ✓ ${name}`);
}
const CODE_RE = /^[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}$/;

// --- Registrierung --------------------------------------------------------------
let magnus, mama, fremder, magnusHome, elternHome, fremdHome;

await test('Ohne Einladung und ohne Allowlist: keine Registrierung, auch nicht als Erster', async () => {
  await asAuthAdmin();
  await fails(`insert into auth.users (email) values ('erster@example.org')`, [], /Einladungscode/, 'leere Datenbank');
});

await test('Allowlist-Konto bekommt nach Bestätigung eigenen Haushalt als Owner', async () => {
  await db.query(`insert into private.signup_allowlist (email) values ('magnus@example.org')`);
  magnus = await signUp('Magnus@Example.org', { display_name: 'Magnus' }, { confirmed: false });
  assert.equal((await q(`select * from public.household_members where user_id = $1`, [magnus])).length, 0, 'vor Bestätigung kein Haushalt');
  await confirm(magnus);
  const p = await one(`select display_name, last_household_id from public.profiles where id = $1`, [magnus]);
  assert.equal(p.display_name, 'Magnus');
  magnusHome = p.last_household_id;
  assert.ok(magnusHome);
  assert.equal((await one(`select role from public.household_members where user_id = $1`, [magnus])).role, 'owner');
  assert.equal((await one(`select name from public.households where id = $1`, [magnusHome])).name, 'Haushalt Magnus');
});

await test('Anonyme Konten werden abgelehnt', async () => {
  await asAuthAdmin();
  await fails(`insert into auth.users (email, is_anonymous) values (null, true)`, [], /Anonyme/, 'anonym');
});

await test('Jedes Konto legt weitere Haushalte an', async () => {
  await asSuper();
  await db.query(`insert into public.app_admins (user_id) values ($1)`, [magnus]); // für admin_stats
  await as(magnus);
  elternHome = (await one(`select public.create_household('Eltern') as id`)).id;
  const hs = await q(`select name from public.households order by name`);
  assert.deepEqual(hs.map((h) => h.name), ['Eltern', 'Haushalt Magnus']);
});

await test('Einladungscode: Format mit 64 Bit, gespeichert nur als Hash', async () => {
  const codes = [];
  for (let i = 0; i < 40; i++) codes.push(await newCode(magnus, elternHome));
  for (const c of codes) assert.match(c, CODE_RE);
  const last = new Set(codes.map((c) => c.at(-1)));
  assert.ok(last.size > 4, `letzte Stelle zufällig (nicht nur 8/9/A/B): ${[...last].join('')}`);
  await as(magnus);
  const dump = JSON.stringify(await q(`select * from public.invitations`));
  for (const c of codes) assert.ok(!dump.includes(c), 'kein Klartext');
  await asSuper();
  await db.query(`update public.invitations set revoked_at = now() where revoked_at is null`);
});

await test('Mama: Code bei Registrierung, Beitritt erst nach Bestätigung, Code nicht in Kontodaten', async () => {
  const code = await newCode(magnus, elternHome);
  mama = await signUp('mama@example.org', { display_name: 'Mama', invite_code: code.toLowerCase() }, { confirmed: false });
  const meta = (await one(`select raw_user_meta_data as m from auth.users where id = $1`, [mama])).m;
  assert.ok(!JSON.stringify(meta).includes(code) && !('invite_code' in meta), 'Code entfernt');
  assert.equal((await q(`select * from public.household_members where user_id = $1`, [mama])).length, 0, 'vor Bestätigung kein Mitglied');
  await as(magnus);
  assert.deepEqual((await q(`select display_name from public.profiles order by 1`)).map((r) => r.display_name), ['Magnus'], 'unbestätigt unsichtbar');
  await confirm(mama);
  await as(mama);
  assert.deepEqual((await q(`select name from public.households`)).map((h) => h.name), ['Eltern']);
  assert.equal((await one(`select last_household_id from public.profiles where id = $1`, [mama])).last_household_id, elternHome);
  assert.equal((await one(`select role from public.household_members where user_id = $1`, [mama])).role, 'member');
  await asAuthAdmin();
  await fails(`insert into auth.users (email, raw_user_meta_data) values ('x@example.org', $1)`, [{ invite_code: code }], /Einladungscode/, 'Code verbraucht');
});

await test('Fremder kommt per Einladung, Magnus tritt aus, Fremder wird Owner', async () => {
  await as(magnus);
  fremdHome = (await one(`select public.create_household('Fremd') as id`)).id;
  const code = await newCode(magnus, fremdHome);
  fremder = await signUp('fremd@example.org', { invite_code: code });
  await as(magnus);
  await db.query(`select public.leave_household($1)`, [fremdHome]);
  await as(fremder);
  assert.deepEqual((await q(`select name from public.households`)).map((h) => h.name), ['Fremd']);
  assert.equal((await one(`select role from public.household_members where user_id = $1`, [fremder])).role, 'owner');
});

// --- Liste --------------------------------------------------------------------
const ITEM = 'aaaaaaaa-0000-4000-8000-000000000001';

await test('Liste: Mitglieder schreiben, der Server stempelt', async () => {
  await as(mama);
  await db.query(`insert into public.shopping_items (id, household_id, raw_text) values ($1, $2, 'Milch')`, [ITEM, elternHome]);
  await as(magnus);
  assert.equal((await one(`select created_by from public.shopping_items where id = $1`, [ITEM])).created_by, mama);
  await db.query(`update public.shopping_items set checked_at = now() where id = $1`, [ITEM]);
  const done = await one(`select checked_by, updated_by from public.shopping_items where id = $1`, [ITEM]);
  assert.equal(done.checked_by, magnus);
  assert.equal(done.updated_by, magnus);
});

await test('Abhaken ist idempotent, Rückgängig möglich', async () => {
  await as(mama);
  await db.query(`update public.shopping_items set checked_at = now() + interval '1 hour' where id = $1`, [ITEM]);
  assert.equal((await one(`select checked_by from public.shopping_items where id = $1`, [ITEM])).checked_by, magnus);
  await db.query(`update public.shopping_items set checked_at = null where id = $1`, [ITEM]);
  const it = await one(`select checked_at, checked_by from public.shopping_items where id = $1`, [ITEM]);
  assert.equal(it.checked_at, null);
  assert.equal(it.checked_by, null);
});

await test('Upsert vom Gerät geht, Haushalt und Ersteller bleiben fest', async () => {
  await as(magnus);
  await db.query(
    `insert into public.shopping_items (id, household_id, raw_text, quantity) values ($1, $2, 'Milch 1,5 %', 2)
     on conflict (id) do update set household_id = excluded.household_id, raw_text = excluded.raw_text, quantity = excluded.quantity`,
    [ITEM, elternHome],
  );
  const it = await one(`select household_id, raw_text, quantity, created_by from public.shopping_items where id = $1`, [ITEM]);
  assert.equal(it.raw_text, 'Milch 1,5 %');
  assert.equal(Number(it.quantity), 2);
  assert.equal(it.created_by, mama);
  await db.query(`update public.shopping_items set household_id = $2 where id = $1`, [ITEM, magnusHome]);
  assert.equal((await one(`select household_id from public.shopping_items where id = $1`, [ITEM])).household_id, elternHome, 'nicht umgehängt');
  await fails(`update public.shopping_items set created_by = $2 where id = $1`, [ITEM, magnus], /permission denied/, 'created_by');
});

await test('Menge mit Einheit: Mitglieder setzen sie, unbekannte Einheit wird abgelehnt', async () => {
  await as(mama);
  await db.query(`update public.shopping_items set quantity = 500, unit = 'g' where id = $1`, [ITEM]);
  const it = await one(`select quantity, unit from public.shopping_items where id = $1`, [ITEM]);
  assert.equal(Number(it.quantity), 500);
  assert.equal(it.unit, 'g');
  await fails(`update public.shopping_items set unit = 'tonnen' where id = $1`, [ITEM], /check constraint/, 'Einheit');
  await as(fremder);
  await db.query(`update public.shopping_items set unit = 'kg' where id = $1`, [ITEM]);
  await as(mama);
  assert.equal((await one(`select unit from public.shopping_items where id = $1`, [ITEM])).unit, 'g', 'Fremder ändert nichts');
});

await test('Fremde: nichts lesen, nichts schreiben, auch nicht per Upsert', async () => {
  await as(fremder);
  assert.equal((await q(`select * from public.shopping_items`)).length, 0);
  await fails(`insert into public.shopping_items (id, household_id, raw_text) values (gen_random_uuid(), $1, 'Hack')`, [elternHome], /row-level security/, 'Insert fremd');
  await fails(
    `insert into public.shopping_items (id, household_id, raw_text) values ($1, $2, 'Hack') on conflict (id) do update set raw_text = excluded.raw_text`,
    [ITEM, fremdHome], /row-level security/, 'Upsert auf fremde ID');
  assert.equal((await db.query(`update public.shopping_items set raw_text = 'Hack'`)).affectedRows, 0);
  assert.equal((await q(`select * from public.household_members where household_id = $1`, [elternHome])).length, 0);
  assert.equal((await q(`select * from public.profiles where id in ($1, $2)`, [magnus, mama])).length, 0);
  assert.ok((await q(`select household_id from public.invitations`)).every((r) => r.household_id === fremdHome));
  await fails(`truncate public.shopping_items`, [], /permission denied/, 'TRUNCATE');
});

// --- Profile, Mitglieder, Haushalte ---------------------------------------------
await test('Profile: Namen der Mitglieder sichtbar, fremde nicht, nur erlaubte Spalten', async () => {
  await as(mama);
  assert.deepEqual((await q(`select display_name from public.profiles order by 1`)).map((r) => r.display_name), ['Magnus', 'Mama']);
  assert.equal((await db.query(`update public.profiles set display_name = 'Hack' where id = $1`, [magnus])).affectedRows, 0);
  await fails(`update public.profiles set last_seen_on = '2099-01-01' where id = $1`, [mama], /permission denied/, 'Statistik fälschen');
  await fails(`update public.profiles set last_household_id = $2 where id = $1`, [mama, '00000000-0000-4000-8000-000000000000'], /foreign key/, 'erfundener Haushalt');
});

await test('Mitglieder: kein direktes Eintragen oder Löschen, nur Owner entfernt andere', async () => {
  await as(mama);
  await fails(`insert into public.household_members (household_id, user_id) values ($1, $2)`, [elternHome, fremder], /permission denied/, 'Insert');
  await fails(`delete from public.household_members where user_id = $1`, [magnus], /permission denied/, 'Delete');
  await fails(`select public.remove_member($1, $2)`, [elternHome, magnus], /only owners/, 'Mitglied entfernt Owner');
  await fails(`select public.create_invitation($1)`, [elternHome], /only owners/, 'Mitglied lädt ein');
  await as(magnus);
  await fails(`select public.remove_member($1, $2)`, [elternHome, magnus], /leave_household/, 'Owner entfernt sich selbst');
  await as(fremder);
  await fails(`select public.remove_member($1, $2)`, [elternHome, mama], /only owners/, 'Fremder');
});

await test('Haushalt: nur Owner benennt um, sonst nichts änderbar', async () => {
  await as(mama);
  assert.equal((await db.query(`update public.households set name = 'Hack' where id = $1`, [elternHome])).affectedRows, 0);
  await as(magnus);
  assert.equal((await db.query(`update public.households set name = 'Eltern Bingen' where id = $1`, [elternHome])).affectedRows, 1);
  await fails(`update public.households set created_by = $2 where id = $1`, [elternHome, mama], /permission denied/, 'created_by');
  await fails(`delete from public.households where id = $1`, [elternHome], /permission denied/, 'löschen');
});

// --- Einladungen mit bestehendem Konto -------------------------------------------
await test('Einladung annehmen: mehrfach nutzbar, Mitglied verbraucht nichts, Raten gedrosselt', async () => {
  const code = await newCode(magnus, magnusHome, 2);
  await as(mama);
  assert.equal((await one(`select public.accept_invitation($1) as id`, [code])).id, magnusHome);
  assert.equal((await one(`select public.accept_invitation($1) as id`, [code])).id, magnusHome, 'nochmal: schon Mitglied');
  await asSuper();
  assert.equal((await one(`select used_count from public.invitations where code_hash = private.code_hash($1)`, [code])).used_count, 1);
  await as(fremder);
  for (let i = 0; i < 10; i++) {
    assert.equal((await one(`select public.accept_invitation($1) as id`, [`0000-0000-0000-000${i}`])).id, null, `Fehlversuch ${i}`);
  }
  await fails(`select public.accept_invitation($1)`, [code], /too many attempts/, 'gesperrt nach 10 Fehlversuchen');
});

await test('Abgelaufene und widerrufene Einladungen gelten nicht, nur Owner widerruft', async () => {
  const c1 = await newCode(magnus, magnusHome);
  const c2 = await newCode(magnus, magnusHome);
  await asSuper();
  await db.query(`update public.invitations set expires_at = now() - interval '1 minute' where code_hash = private.code_hash($1)`, [c1]);
  const inv = await one(`select id from public.invitations where code_hash = private.code_hash($1)`, [c2]);
  await as(mama);
  await db.query(`select public.revoke_invitation($1)`, [inv.id]);
  await asSuper();
  assert.equal((await one(`select revoked_at from public.invitations where id = $1`, [inv.id])).revoked_at, null, 'Mitglied kann nicht widerrufen');
  await as(magnus);
  await db.query(`select public.revoke_invitation($1)`, [inv.id]);
  await asAuthAdmin();
  await fails(`insert into auth.users (email, raw_user_meta_data) values ('a@example.org', $1)`, [{ invite_code: c1 }], /Einladungscode/, 'abgelaufen');
  await fails(`insert into auth.users (email, raw_user_meta_data) values ('b@example.org', $1)`, [{ invite_code: c2 }], /Einladungscode/, 'widerrufen');
});

await test('Einladung wird vor der Bestätigung ungültig: Konto ohne Haushalt', async () => {
  const code = await newCode(magnus, magnusHome);
  const spaet = await signUp('spaet@example.org', { invite_code: code }, { confirmed: false });
  await asSuper();
  const invId = (await one(`select invitation_id as id from private.pending_invitations where user_id = $1`, [spaet])).id;
  await as(magnus);
  await db.query(`select public.revoke_invitation($1)`, [invId]);
  await confirm(spaet);
  assert.equal((await q(`select * from public.household_members where user_id = $1`, [spaet])).length, 0);
  await db.query(`delete from auth.users where id = $1`, [spaet]);
});

await test('Kontodaten ändern schmuggelt weder Code noch Einladung ein', async () => {
  const fremdInv = await newCode(magnus, magnusHome);
  await asSuper();
  const invId = (await one(`select id from public.invitations where code_hash = private.code_hash($1)`, [fremdInv])).id;
  const late = await signUp('spaet2@example.org', { invite_code: await newCode(magnus, magnusHome) }, { confirmed: false });
  await asAuthAdmin(); // GoTrue übernimmt Nutzerdaten per Update
  await db.query(`update auth.users set raw_user_meta_data = raw_user_meta_data || $2 where id = $1`,
    [late, { invite_code: fremdInv, pending_invitation: invId }]);
  await asSuper();
  const meta = (await one(`select raw_user_meta_data as m from auth.users where id = $1`, [late])).m;
  assert.ok(!('invite_code' in meta), 'Code per Update entfernt');
  assert.notEqual((await one(`select invitation_id from private.pending_invitations where user_id = $1`, [late])).invitation_id, invId, 'Kontodaten zählen nicht');
  await db.query(`delete from auth.users where id = $1`, [late]);
});

await test('Später angelegte Funktionen in private sind nicht aufrufbar', async () => {
  await db.exec(`create function private.later() returns int language sql as 'select 1'`);
  for (const role of ['anon', 'authenticated']) {
    assert.equal((await one(`select has_function_privilege($1, 'private.later()', 'execute') as ok`, [role])).ok, false, role);
  }
  await db.exec(`drop function private.later()`);
});

// --- Rechte von anon und interne Funktionen ------------------------------------
await test('Anonym: keine Daten, nur Version, Nutzungsdaten, Einladung prüfen', async () => {
  await asAnon();
  for (const t of ['public.profiles', 'public.households', 'public.household_members', 'public.invitations', 'public.shopping_items', 'public.app_admins', 'private.invite_attempts', 'private.signup_allowlist']) {
    await fails(`select * from ${t}`, [], /permission denied/, `anon liest ${t}`);
  }
  await asSuper();
  const fns = await q(`select p.oid::regprocedure::text as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                       where n.nspname in ('public', 'private')`);
  assert.ok(fns.length > 15);
  for (const { sig } of fns) {
    const ok = (await one(`select has_function_privilege('anon', $1::regprocedure, 'execute') as ok`, [sig])).ok;
    // Ohne Konto: Version prüfen, Nutzungsdaten einliefern, Einladung vorab prüfen
    assert.equal(ok, ['min_app_version()', 'track_events(jsonb)', 'check_invitation(text)'].includes(sig), `anon darf ${sig}`);
  }
  await asAnon();
  assert.equal((await one(`select public.min_app_version() as v`)).v, 2);
});

await test('Interne Funktionen und Tabellen sind für Konten gesperrt', async () => {
  await as(mama);
  for (const f of [`private.find_invitation('x')`, `private.code_hash('x')`, `private.join_after_confirmation(null::auth.users)`]) {
    await fails(`select ${f}`, [], /permission denied/, f);
  }
  await fails(`select * from private.invite_attempts`, [], /permission denied/, 'invite_attempts');
  await fails(`insert into private.signup_allowlist values ('mama@example.org')`, [], /permission denied/, 'Allowlist');
  await fails(`insert into public.app_admins (user_id) values ($1)`, [mama], /permission denied/, 'sich zum Admin machen');
  assert.equal((await q(`select * from public.app_admins`)).length, 0, 'Admin-Liste unsichtbar');
});

await test('Admin-Statistik nur für Admins, nur Zahlen', async () => {
  await as(mama);
  await fails(`select public.admin_stats()`, [], /admins only/, 'kein Admin');
  await as(magnus);
  await db.query(`select public.touch_last_seen()`);
  const s = (await one(`select public.admin_stats() as s`)).s;
  assert.equal(s.accounts, 3);
  assert.equal(s.active_7d, 1);
  assert.equal(s.households, 3, 'Magnus, Eltern, Fremd');
  assert.equal(s.shared_households, 2);
  assert.ok(s.db_bytes > 0);
  assert.ok(!JSON.stringify(s).includes('Milch'), 'keine Produktnamen');
});

// --- Nutzungsdaten -------------------------------------------------------------
const DEV_A = 'dddddddd-0000-4000-8000-00000000000a';
const DEV_B = 'dddddddd-0000-4000-8000-00000000000b';
const SES_A = 'eeeeeeee-0000-4000-8000-00000000000a';
const SES_B = 'eeeeeeee-0000-4000-8000-00000000000b';
const ev = (install, session, name, screen = null, at = null, props = {}) =>
  ({ install_id: install, session_id: session, name, screen, at, props, platform: 'ios', app_version: 't' });
async function track(events) {
  return (await one(`select public.track_events($1::jsonb) as n`, [JSON.stringify(events)])).n;
}

await test('Nutzungsdaten: ohne Konto einliefern, aber nicht lesen; Konto wird angehängt', async () => {
  const t0 = Date.now() - 600_000;
  const at = (s) => new Date(t0 + s * 1000).toISOString();
  await asAnon();
  assert.equal(await track([
    ev(DEV_A, SES_A, 'screen_view', 'start', at(0)),
    ev(DEV_A, SES_A, 'start_register_tap', 'start', at(5)),
    ev(DEV_A, SES_A, 'screen_view', 'konto', at(6)),
    ev(DEV_A, SES_A, 'signup_submitted', 'konto', at(40)),
  ]), 4);
  await fails(`select * from public.app_events`, [], /permission denied/, 'anon liest Ereignisse');
  // Gerät B bricht nach dem Start ab
  assert.equal(await track([ev(DEV_B, SES_B, 'screen_view', 'start', at(1)), ev(DEV_B, SES_B, 'start_guest_tap', 'start', at(9))]), 2);
  // Angemeldet: user_id kommt vom Server, nicht vom Gerät
  await as(mama);
  assert.equal(await track([{ ...ev(DEV_A, SES_A, 'signup_verified', 'konto', at(90)), user_id: magnus }]), 1);
  await fails(`select * from public.app_events`, [], /permission denied/, 'Konto liest Ereignisse');
  await asSuper();
  const last = await one(`select user_id from public.app_events where name = 'signup_verified'`);
  assert.equal(last.user_id, mama, 'user_id = auth.uid(), nicht aus der Nutzlast');
});

await test('Nutzungsdaten: Prüfungen und Drossel', async () => {
  await asAnon();
  await fails(`select public.track_events($1::jsonb)`, [JSON.stringify([ev(DEV_A, SES_A, 'Böser Name')])], /check constraint/, 'Name');
  await fails(`select public.track_events($1::jsonb)`, [JSON.stringify(Array(51).fill(ev(DEV_A, SES_A, 'x_y')))], /too many/, 'Stapel');
  const big = { text: 'x'.repeat(2000) };
  await fails(`select public.track_events($1::jsonb)`, [JSON.stringify([ev(DEV_A, SES_A, 'big_one', null, null, big)])], /check constraint/, 'Nutzlast');
  // Fremdes Gerät im selben Stapel wird ignoriert
  assert.equal(await track([ev(DEV_B, SES_B, 'mix_a'), ev(DEV_A, SES_A, 'mix_b')]), 1);
  // Zeit aus der Zukunft wird auf jetzt gesetzt
  await track([ev(DEV_B, SES_B, 'future_ev', null, new Date(Date.now() + 86_400_000).toISOString())]);
  await asSuper();
  assert.ok((await one(`select at <= now() as ok from public.app_events where name = 'future_ev'`)).ok);
  // Drossel: 600 pro Stunde und Gerät
  const DEV_C = 'dddddddd-0000-4000-8000-00000000000c';
  await db.query(`insert into public.app_events (install_id, session_id, name) select $1, $1, 'flood' from generate_series(1, 600)`, [DEV_C]);
  await asAnon();
  assert.equal(await track([ev(DEV_C, DEV_C, 'after_flood')]), 0, 'gedrosselt');
});

await test('Auswertungen nur für Admins: Überblick, Trichter, Pfade, Ereignisse', async () => {
  await as(mama);
  await fails(`select public.admin_overview(30)`, [], /admins only/, 'Überblick');
  await fails(`select * from public.admin_funnel(array['a'])`, [], /admins only/, 'Trichter');
  await fails(`select * from public.admin_paths()`, [], /admins only/, 'Pfade');
  await fails(`select * from public.admin_recent_events()`, [], /admins only/, 'Ereignisse');
  await as(magnus);
  const o = (await one(`select public.admin_overview(30) as o`)).o;
  assert.equal(o.accounts, 3);
  assert.ok(o.devices_7d >= 2);
  assert.ok(o.by_day.length >= 1);
  const funnel = await q(`select * from public.admin_funnel(array['screen_view', 'start_register_tap', 'signup_submitted', 'signup_verified'], now() - interval '1 day')`);
  // A geht bis zur Bestätigung durch, B bricht nach dem Start ab
  assert.deepEqual(funnel.map((f) => Number(f.devices)), [2, 1, 1, 1]);
  // Schritt mit Bildschirm: "screen_view:konto" nur A
  const withScreen = await q(`select * from public.admin_funnel(array['screen_view:start', 'screen_view:konto'], now() - interval '1 day')`);
  assert.deepEqual(withScreen.map((f) => Number(f.devices)), [2, 1]);
  assert.ok(Number(funnel[2].median_seconds) > 30, 'Dauer seit Schritt davor');
  const paths = await q(`select * from public.admin_paths(now() - interval '1 day', 6)`);
  const link = (s, t) => Number(paths.find((p) => p.source === s && p.target === t)?.sessions ?? 0);
  assert.equal(link('1. start', '2. konto'), 1);
  assert.equal(link('1. start', '2. Ende'), 1, 'B bricht nach dem Start ab');
  assert.equal(link('2. konto', '3. Ende'), 1);
  const recent = await q(`select * from public.admin_recent_events(5)`);
  assert.equal(recent.length, 5);
  assert.equal(recent[0].device.length, 8, 'Gerät nur gekürzt');
});

await test('Konto löschen löscht seine Nutzungsdaten', async () => {
  await asSuper();
  const before = Number((await one(`select count(*) as c from public.app_events where user_id = $1`, [mama])).c);
  assert.ok(before > 0);
  const fk = await one(`select confdeltype from pg_constraint where conname = 'app_events_user_id_fkey'`);
  assert.equal(fk.confdeltype, 'c', 'on delete cascade');
});

await test('Gruppen für alle: Mama legt eigene Gruppe an, Einladung als Mit-Owner', async () => {
  await as(mama);
  const kegel = (await one(`select public.create_household('Kegelclub') as id`)).id;
  await as(magnus);
  await fails(`select public.create_invitation($1, 1, 'owner')`, [kegel], /only owners/, 'fremde Gruppe');
  await as(mama);
  const code = (await one(`select public.create_invitation($1, 1, 'owner') as code`, [kegel])).code;
  await as(magnus);
  assert.equal((await one(`select public.accept_invitation($1) as id`, [code])).id, kegel);
  assert.equal((await one(`select role from public.household_members where household_id = $1 and user_id = $2`, [kegel, magnus])).role, 'owner');
  // Gleichberechtigt: Magnus kann jetzt selbst einladen und umbenennen
  assert.match((await one(`select public.create_invitation($1) as code`, [kegel])).code, CODE_RE);
  assert.equal((await db.query(`update public.households set name = 'Kegelclub Bingen' where id = $1`, [kegel])).affectedRows, 1);
  await as(mama);
  await db.query(`select public.leave_household($1)`, [kegel]);
  await as(magnus);
  await db.query(`select public.leave_household($1)`, [kegel]);
  await asSuper();
  assert.equal((await q(`select * from public.households where id = $1`, [kegel])).length, 0);
});

await test('Rollen: nur Owner ändern sie, der letzte Owner bleibt Owner', async () => {
  await as(mama);
  await fails(`select public.set_member_role($1, $2, 'owner')`, [elternHome, mama], /only owners/, 'Mitglied befördert sich');
  await as(magnus);
  await fails(`select public.set_member_role($1, $2, 'member')`, [elternHome, magnus], /last owner/, 'letzter Owner');
  await db.query(`select public.set_member_role($1, $2, 'owner')`, [elternHome, mama]);
  await as(mama);
  await db.query(`select public.set_member_role($1, $2, 'member')`, [elternHome, mama]);
  assert.equal((await one(`select role from public.household_members where household_id = $1 and user_id = $2`, [elternHome, mama])).role, 'member');
});

await test('Höchstens 20 Mitgliedschaften pro Konto', async () => {
  await as(fremder);
  const ids = [];
  const have = Number((await one(`select count(*) as n from public.household_members where user_id = $1`, [fremder])).n);
  for (let i = have; i < 20; i++) ids.push((await one(`select public.create_household($1) as id`, [`G${i}`])).id);
  await fails(`select public.create_household('Zu viel')`, [], /too many households/, '21.');
  for (const id of ids) await db.query(`select public.leave_household($1)`, [id]);
});

// --- Austritt und Löschen ---------------------------------------------------------
await test('Owner verlässt Haushalt: nächstes Mitglied wird Owner', async () => {
  await as(magnus);
  await db.query(`select public.leave_household($1)`, [elternHome]);
  await as(mama);
  assert.equal((await one(`select role from public.household_members where household_id = $1 and user_id = $2`, [elternHome, mama])).role, 'owner');
  await as(magnus);
  assert.equal((await q(`select * from public.shopping_items`)).length, 0, 'Magnus sieht die Eltern-Liste nicht mehr');
});

await test('Einladung vorab prüfen: auch ohne Konto, verbraucht den Code nicht, gedrosselt', async () => {
  const code = await newCode(magnus, magnusHome);
  await asAnon();
  const info = (await one(`select public.check_invitation($1) as i`, [code.toLowerCase()])).i;
  assert.equal(info.role, 'member');
  assert.equal(typeof info.household, 'string');
  assert.equal((await one(`select public.check_invitation('AAAA-BBBB-CCCC-DDDD') as i`)).i, null, 'falscher Code');
  await fails(`select * from private.invite_checks`, [], /permission denied/, 'anon liest Fehlversuche');
  await asSuper();
  assert.equal((await one(`select used_count from public.invitations where code_hash = private.code_hash($1)`, [code])).used_count, 0, 'nicht verbraucht');
  assert.equal((await one(`select count(*)::int as n from private.invite_checks`)).n, 1, 'Fehlversuch gezählt');
  await db.query(`insert into private.invite_checks select now() from generate_series(1, 300)`);
  await asAnon();
  await fails(`select public.check_invitation($1)`, [code], /too many/, 'Drossel');
  await asSuper();
  await db.query(`delete from private.invite_checks`);
});

await test('App-Einladung: jeder darf, Neuer bekommt eigenen Haushalt, mit Konto nicht einlösbar', async () => {
  await as(mama);
  const code = (await one(`select public.create_app_invitation() as c`)).c;
  assert.match(code, CODE_RE);
  assert.equal((await q(`select * from public.invitations where household_id is null`)).length, 1, 'eigene sichtbar');
  await as(fremder);
  assert.equal((await q(`select * from public.invitations where household_id is null`)).length, 0, 'fremde nicht');
  await as(magnus);
  await fails(`select public.accept_invitation($1)`, [code], /app invitation/, 'mit Konto einlösen');
  await asAnon();
  const info = (await one(`select public.check_invitation($1) as i`, [code])).i;
  assert.equal(info.kind, 'app');
  assert.equal(info.household, null);
  assert.equal(info.from, 'Mama');
  const neu = await signUp('freundin@example.org', { invite_code: code, display_name: 'Freundin' }, { confirmed: false });
  assert.equal((await q(`select * from public.household_members where user_id = $1`, [neu])).length, 0, 'vor Bestätigung nichts');
  await confirm(neu);
  const m = await one(`select m.role, h.name from public.household_members m join public.households h on h.id = m.household_id where m.user_id = $1`, [neu]);
  assert.equal(m.role, 'owner');
  assert.equal(m.name, 'Haushalt Freundin');
  assert.equal((await one(`select used_count from public.invitations where code_hash = private.code_hash($1)`, [code])).used_count, 1);
  await asAnon();
  assert.equal((await one(`select public.check_invitation($1) as i`, [code])).i, null, 'verbraucht');
  await asSuper();
  await db.query(`delete from auth.users where id = $1`, [neu]);
  await db.query(`delete from private.invite_checks`);
});

await test('App-Einladung: höchstens 10 pro Tag, ohne Konto keine', async () => {
  await asAnon();
  await fails(`select public.create_app_invitation()`, [], /permission denied/, 'anon');
  await as(fremder);
  for (let i = 0; i < 10; i++) await db.query(`select public.create_app_invitation()`);
  await fails(`select public.create_app_invitation()`, [], /too many invitations/, 'Drossel');
  await asSuper();
  await db.query(`delete from public.invitations where household_id is null`);
});

await test('Gruppen-Einladung: Prüfung nennt Gruppe und Einladenden', async () => {
  const code = await newCode(magnus, magnusHome);
  await asAnon();
  const info = (await one(`select public.check_invitation($1) as i`, [code])).i;
  assert.equal(info.kind, 'group');
  assert.equal(info.from, 'Magnus');
  assert.ok(info.household);
});

await test('Angebotsmelder: eigene gemerkte Produkte, Treffer nur dazu, schreiben nur die Funktion', async () => {
  await as(mama);
  await db.query(`insert into public.offer_watches (brand, product, zip) values ('Monster Energy', 'Energy Drink', '55411')`);
  await fails(`insert into public.offer_watches (brand, product, zip) values ('X', 'Y', '5541')`, [], /check constraint/, 'PLZ');
  await fails(`insert into public.offer_watches (user_id, brand, product, zip) values ($1, 'X', 'Y', '55411')`, [fremder], /row-level security/, 'für andere');
  await fails(`insert into public.offer_hits (offer_id, zip, brand, product, chain) values (1, '55411', 'Monster Energy', 'Energy Drink', 'rewe')`, [], /permission denied/, 'Konto schreibt Treffer');
  await fails(`update public.offer_watches set brand = 'Anders'`, [], /permission denied/, 'nur seen_at änderbar');
  await db.query(`update public.offer_watches set seen_at = now()`);

  await asSuper();
  await db.exec(`set role service_role;`);
  await db.query(`insert into public.offer_hits (offer_id, zip, brand, product, chain, price_cents, valid_to) values
    (1, '55411', 'Monster Energy', 'Energy Drink', 'rewe', 99, current_date),
    (2, '55411', 'Ferrero', 'Mon Chéri', 'edeka', 329, current_date),
    (3, '10115', 'Monster Energy', 'Energy Drink', 'penny', 89, current_date)`);
  await db.query(`insert into public.offer_melder_runs (kind, requests) values ('daily', 1)`);

  await as(mama);
  assert.deepEqual((await q(`select offer_id from public.offer_hits order by 1`)).map((r) => Number(r.offer_id)), [1], 'nur gemerkt + eigene PLZ');
  await fails(`select * from public.offer_melder_runs`, [], /permission denied/, 'Protokoll');
  await db.query(`insert into public.offer_watches (brand, product, zip) values ('monster', '*', '55411')`);
  await db.query(`delete from public.offer_watches where product = 'Energy Drink'`);
  assert.deepEqual((await q(`select offer_id from public.offer_hits order by 1`)).map((r) => Number(r.offer_id)), [1], 'Marke enthält Begriff, Mon Chéri nicht');
  await db.query(`delete from public.offer_watches where product = '*'`);
  await as(fremder);
  assert.equal((await q(`select * from public.offer_hits`)).length, 0, 'fremdes Konto sieht nichts');
  assert.equal((await q(`select * from public.offer_watches`)).length, 0, 'fremde Merkliste unsichtbar');
  await asAnon();
  await fails(`select * from public.offer_hits`, [], /permission denied/, 'anon');
  await fails(`select * from public.offer_watches`, [], /permission denied/, 'anon');

  await as(fremder);
  for (let i = 0; i < 30; i++) await db.query(`insert into public.offer_watches (brand, product, zip) values ('B', $1, '55411')`, [`P${i}`]);
  await fails(`insert into public.offer_watches (brand, product, zip) values ('B', 'zu viel', '55411')`, [], /too many watches/, 'höchstens 30');
  await asSuper();
  await db.query(`delete from public.offer_watches where user_id = $1`, [fremder]);
});

await test('Preisverlauf: lesen nur zu Gemerktem, schreiben nur die Funktion', async () => {
  await as(mama);
  await db.query(`insert into public.offer_watches (brand, product, zip) values ('Monster Energy', 'Energy Drink', '55411')`);
  await fails(`insert into public.offer_price_history (offer_id, zip, brand, product, chain) values (1, '55411', 'Monster Energy', 'Energy Drink', 'rewe')`, [], /permission denied/, 'Konto schreibt Verlauf');

  await asSuper();
  await db.exec(`set role service_role;`);
  await db.query(`insert into public.offer_price_history (offer_id, zip, brand, product, chain, price_cents, valid_from) values
    (11, '55411', 'Monster Energy', 'Energy Drink', 'rewe', 99, current_date - 60),
    (12, '55411', 'Monster Energy', 'Energy Drink', 'penny', 111, current_date),
    (13, '55411', 'Ferrero', 'Mon Chéri', 'edeka', 329, current_date),
    (14, '10115', 'Monster Energy', 'Energy Drink', 'penny', 89, current_date)`);
  // nur anhängen: gleiche Angebots-ID + PLZ ein zweites Mal geht nicht
  await fails(`insert into public.offer_price_history (offer_id, zip, brand, product, chain) values (11, '55411', 'X', 'Y', 'rewe')`, [], /duplicate key/, 'doppelt');

  await as(mama);
  assert.deepEqual((await q(`select offer_id from public.offer_price_history order by 1`)).map((r) => Number(r.offer_id)), [11, 12], 'nur gemerkt + eigene PLZ');
  await fails(`delete from public.offer_price_history`, [], /permission denied/, 'Konto löscht Verlauf');
  await as(fremder);
  assert.equal((await q(`select * from public.offer_price_history`)).length, 0, 'fremdes Konto sieht nichts');
  await asAnon();
  await fails(`select * from public.offer_price_history`, [], /permission denied/, 'anon');
  await asSuper();
  await db.query(`delete from public.offer_watches where user_id = $1`, [mama]);
});

await test('Wo gibt es X: Meldungen für alle sichtbar, Meldende bleiben verborgen', async () => {
  await as(magnus);
  await db.query(`select public.report_product('osm-n4242', 'Kimchi', 349)`);
  await db.query(`select public.report_product('osm-n4242', '  kimchi ', null)`); // gleiche Meldung → nur Datum neu
  await db.query(`select public.report_product('osm-n7', 'Kimchi')`);
  await as(mama);
  await db.query(`select public.report_product('osm-n4242', 'KIMCHI', 299)`);

  // Fremdes Konto sieht die Bündel, nicht wer gemeldet hat
  await as(fremder);
  const rows = await q(`select * from public.reports_for_product('kimchi') order by store_id`);
  assert.deepEqual(rows.map((r) => [r.store_id, Number(r.reports), r.mine]), [['osm-n4242', 2, false], ['osm-n7', 1, false]]);
  assert.equal(rows[0].last_price_cents, 299, 'letzter Preis');
  assert.ok(!('user_id' in rows[0]), 'keine user_id im Ergebnis');
  assert.equal((await q(`select * from public.product_reports`)).length, 0, 'Tabelle: fremde Zeilen unsichtbar');
  const store = await q(`select * from public.reports_for_store('osm-n4242')`);
  assert.deepEqual(store.map((r) => [r.product_key, Number(r.reports)]), [['kimchi', 2]]);

  // Eigene Meldung markiert, eigene Zeilen lesbar, doppelte Meldung zählt einmal
  await as(magnus);
  assert.equal((await one(`select mine from public.reports_for_product('Kimchi') where store_id = 'osm-n4242'`)).mine, true);
  assert.equal((await q(`select * from public.product_reports`)).length, 2, 'eigene Zeilen');
  assert.equal((await one(`select price_cents from public.product_reports where store_id = 'osm-n4242'`)).price_cents, null, 'erneute Meldung ohne Preis ersetzt Preis');

  // Nicht erlaubt
  await fails(`insert into public.product_reports (store_id, product, product_key) values ('osm-n1', 'X', 'x')`, [], /permission denied/, 'direkt schreiben');
  await fails(`update public.product_reports set price_cents = 1`, [], /permission denied/, 'direkt ändern');
  await fails(`delete from public.product_reports`, [], /permission denied/, 'direkt löschen');
  await fails(`select public.report_product('Osm N1!', 'Kimchi')`, [], /check constraint/, 'Laden-ID');
  await fails(`select public.report_product('osm-n1', 'K')`, [], /check constraint/, 'zu kurzer Name');
  await fails(`select public.report_product('osm-n1', 'Kimchi', 0)`, [], /check constraint/, 'Preis 0');
  await fails(`select public.report_product('osm-n1', 'Kimchi', 100001)`, [], /check constraint/, 'Preis zu hoch');

  // Fremde Meldung lässt sich nicht zurückziehen, eigene schon
  await as(fremder);
  await db.query(`select public.delete_report('osm-n4242', 'kimchi')`);
  assert.equal(Number((await one(`select reports from public.reports_for_product('kimchi') where store_id = 'osm-n4242'`)).reports), 2, 'fremd: nichts gelöscht');
  await as(mama);
  await db.query(`select public.delete_report('osm-n4242', 'Kimchi')`);
  assert.equal(Number((await one(`select reports from public.reports_for_product('kimchi') where store_id = 'osm-n4242'`)).reports), 1, 'eigene gelöscht');

  // Alte Meldungen (> 180 Tage) fallen aus der Suche
  await asSuper();
  await db.query(`update public.product_reports set reported_at = now() - interval '181 days' where store_id = 'osm-n7'`);
  await as(fremder);
  assert.equal((await q(`select * from public.reports_for_product('kimchi') where store_id = 'osm-n7'`)).length, 0, 'zu alt');

  // Anonym: nichts
  await asAnon();
  await fails(`select * from public.reports_for_product('kimchi')`, [], /permission denied/, 'anon lesen');
  await fails(`select public.report_product('osm-n1', 'Kimchi')`, [], /permission denied/, 'anon melden');
  await fails(`select * from public.product_reports`, [], /permission denied/, 'anon Tabelle');

  // Höchstens 30 Meldungen in 24 Stunden
  await as(fremder);
  for (let i = 0; i < 30; i++) await db.query(`select public.report_product($1, 'Kimchi')`, [`osm-n${1000 + i}`]);
  await fails(`select public.report_product('osm-n2000', 'Kimchi')`, [], /too many reports/, 'höchstens 30 am Tag');
  await asSuper();
  await db.query(`delete from public.product_reports where user_id = $1`, [fremder]);
  console.log('    Wo gibt es X: Meldungen geprüft');
});

await test('Owner löscht Konto: Mitglied wird Owner, Haushalt ohne Mitglieder verschwindet', async () => {
  await as(magnus); // Owner von "Haushalt Magnus", Mama ist dort Mitglied
  await db.query(`select public.delete_my_account()`);
  await asSuper();
  assert.equal((await q(`select * from auth.users where id = $1`, [magnus])).length, 0);
  assert.equal((await q(`select * from public.profiles where id = $1`, [magnus])).length, 0);
  assert.equal((await q(`select * from public.product_reports where user_id = $1`, [magnus])).length, 0, 'Meldungen mit Konto gelöscht');
  assert.equal((await one(`select role from public.household_members where household_id = $1 and user_id = $2`, [magnusHome, mama])).role, 'owner');
  await as(fremder);
  await db.query(`select public.delete_my_account()`);
  await asSuper();
  assert.equal((await q(`select * from public.households where id = $1`, [fremdHome])).length, 0, 'Fremd ohne Mitglieder gelöscht');
  assert.equal((await q(`select * from public.invitations where household_id = $1`, [fremdHome])).length, 0, 'Einladungen weg');
});

// --- Ausgabenbuch (Phase 5 A) -----------------------------------------------------
// Eigene Konten, damit die Tests oben nichts beeinflussen:
// Anna (Allowlist, eigener Haushalt, legt "WG" an), Ben (nur per Einladung in der WG,
// kein eigener Haushalt), Carl (Allowlist, Fremder).
let anna, ben, carl, wg, carlHome, pAnna, pBen, pCarl;
const uuid = async () => (await one(`select gen_random_uuid() as id`)).id;
const item = (title, cents, extra = {}) => ({ title, line_cents: cents, quantity: 1, kind: 'artikel', ...extra });
async function save(user, p) {
  await as(user);
  return (await one(`select public.save_purchase($1::jsonb) as r`, [JSON.stringify(p)])).r;
}

await test('Ausgaben: Teilnehmer folgen den Mitgliedschaften, mit Namen', async () => {
  await db.query(`insert into private.signup_allowlist (email) values ('anna@example.org'), ('carl@example.org')`);
  anna = await signUp('anna@example.org', { display_name: 'Anna' });
  carl = await signUp('carl@example.org', { display_name: 'Carl' });
  await as(anna);
  wg = (await one(`select public.create_household('WG') as id`)).id;
  const code = await newCode(anna, wg);
  ben = await signUp('ben@example.org', { display_name: 'Ben', invite_code: code });
  await as(ben);
  assert.equal((await q(`select * from public.household_members where user_id = $1`, [ben])).length, 1, 'Ben nur in der WG');
  const ps = await q(`select id, user_id, display_name from public.participants where household_id = $1 order by display_name`, [wg]);
  assert.deepEqual(ps.map((p) => p.display_name), ['Anna', 'Ben']);
  pAnna = ps.find((p) => p.user_id === anna).id;
  pBen = ps.find((p) => p.user_id === ben).id;
  await as(carl);
  carlHome = (await one(`select last_household_id from public.profiles where id = $1`, [carl])).last_household_id;
  pCarl = (await one(`select id from public.participants where user_id = $1`, [carl])).id;
  assert.equal((await q(`select * from public.participants where household_id = $1`, [wg])).length, 0, 'Fremder sieht keine Teilnehmer');
});

let benPrivate, wgBuy;
await test('Ausgaben: persönliches Buch – nur der Besitzer sieht es, auch ohne eigenen Haushalt', async () => {
  benPrivate = await uuid();
  const r = await save(ben, {
    id: benPrivate, bought_on: '2026-12-02', chain: 'rewe', total_cents: 348, source: 'bon',
    items: [item('MILCH 1L', 119), item('BROT', 229)],
  });
  assert.equal(r.owner_user, ben);
  assert.equal(r.household_id, null);
  assert.equal(r.created_by, ben, 'Stempel vom Server');
  await as(ben);
  assert.equal((await q(`select * from public.purchases where id = $1`, [benPrivate])).length, 1);
  await as(anna);
  assert.equal((await q(`select * from public.purchases where id = $1`, [benPrivate])).length, 0, 'Gruppe sieht privates Buch nicht');
  await as(carl);
  assert.equal((await q(`select * from public.purchases`)).length, 0, 'Fremder sieht nichts');
  await asAnon();
  await fails(`select * from public.purchases`, [], /permission denied/, 'anon');
});

await test('Ausgaben: Gruppen-Einkauf mit Zahler und Anteilen, jedes Mitglied darf ändern', async () => {
  wgBuy = await uuid();
  const r = await save(anna, {
    id: wgBuy, household_id: wg, paid_by: pAnna, bought_on: '2026-12-01', chain: 'edeka', total_cents: 4820,
    source: 'bon', weights: { [pAnna]: 1, [pBen]: 1 }, shares: { [pAnna]: 2422, [pBen]: 2398 }, split_version: 1,
    items: [item('RASIERKLINGEN', 1299, { for: pAnna }), item('EINKAUF REST', 3446), item('PFAND', 75, { kind: 'pfand' })],
  });
  assert.equal(r.household_id, wg);
  assert.equal(r.owner_user, null);
  await as(ben);
  assert.equal((await q(`select * from public.purchases where id = $1`, [wgBuy])).length, 1, 'Mitglied sieht ihn');
  const r2 = await save(ben, { ...r, note: 'Wocheneinkauf', created_by: ben, owner_user: ben });
  assert.equal(r2.updated_by, ben);
  assert.equal(r2.created_by, anna, 'created_by nicht änderbar');
  assert.equal(r2.owner_user, null, 'Buch nicht umhängbar');
  assert.equal(r2.note, 'Wocheneinkauf');
});

await test('Ausgaben: Schreiben nur über save_purchase, mit Prüfungen', async () => {
  await as(anna);
  await fails(`insert into public.purchases (id, owner_user, bought_on, chain, total_cents, source) values (gen_random_uuid(), $1, '2026-12-01', 'rewe', 1, 'bon')`,
    [anna], /permission denied/, 'direktes Insert');
  await fails(`update public.purchases set total_cents = 1 where id = $1`, [wgBuy], /permission denied/, 'direktes Update');
  await fails(`delete from public.purchases where id = $1`, [wgBuy], /permission denied/, 'direktes Delete');
  const base = { household_id: wg, paid_by: pAnna, bought_on: '2026-12-01', chain: 'rewe', total_cents: 300, source: 'bon', items: [item('A', 100), item('B', 200)] };
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), total_cents: 301 })], /Summe der Positionen/, 'Positionssumme');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), shares: { [pAnna]: 150, [pBen]: 149 } })], /Summe der Anteile/, 'Anteilssumme');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), paid_by: pCarl })], /nicht zur Gruppe/, 'fremder Zahler');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), items: [item('A', 100, { for: pCarl }), item('B', 200)] })], /nicht zur Gruppe/, 'fremde Position');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), weights: { [pAnna]: 0 } })], /Schlüssel/, 'Gewicht 0');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), household_id: null })], /persönlichen Buch/, 'Zahler im persönlichen Buch');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), items: [{ title: 'X', line_cents: 300, kind: 'hack' }] })], /Ungültige Position/, 'Art');
  await as(carl);
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid() })], /Kein Mitglied/, 'Fremder in fremde Gruppe');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: wgBuy })], /Kein Zugriff/, 'Fremder ändert fremden Einkauf');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ id: benPrivate, bought_on: '2026-12-02', chain: 'rewe', total_cents: 1, source: 'bon', items: [item('X', 1)] })], /Kein Zugriff/, 'Fremder ändert privates Buch');
  await asAnon();
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid() })], /permission denied/, 'anon');
});

await test('Ausgaben: Löschen nur für Berechtigte', async () => {
  await as(carl);
  await db.query(`select public.delete_purchase($1)`, [wgBuy]);
  await db.query(`select public.delete_purchase($1)`, [benPrivate]);
  await asSuper();
  assert.equal((await q(`select * from public.purchases where id in ($1, $2)`, [wgBuy, benPrivate])).length, 2, 'Fremder löscht nichts');
  const tmp = await uuid();
  await save(ben, { id: tmp, bought_on: '2026-12-02', chain: 'aldi_sued', total_cents: 99, source: 'manuell', items: [item('BROETCHEN', 99)] });
  await as(anna);
  await db.query(`select public.delete_purchase($1)`, [tmp]);
  await asSuper();
  assert.equal((await q(`select * from public.purchases where id = $1`, [tmp])).length, 1, 'Gruppe löscht kein persönliches Buch');
  await as(ben);
  await db.query(`select public.delete_purchase($1)`, [tmp]);
  assert.equal((await q(`select * from public.purchases where id = $1`, [tmp])).length, 0, 'Besitzer löscht');
});

await test('Ausgaben: Ehemalige bleiben in alten Einkäufen, neue Einträge nur mit Aktiven', async () => {
  await as(ben);
  await db.query(`select public.leave_household($1)`, [wg]);
  await as(anna);
  const p = await one(`select left_at, display_name from public.participants where id = $1`, [pBen]);
  assert.ok(p.left_at, 'Austritt vermerkt');
  assert.equal(p.display_name, 'Ben', 'Name bleibt');
  const old = (await one(`select to_jsonb(p) as r from public.purchases p where id = $1`, [wgBuy])).r;
  const r = await save(anna, { ...old, note: 'nach Bens Auszug geändert' });
  assert.equal(r.shares[pBen], 2398, 'alter Einkauf mit Ben bleibt bearbeitbar');
  await as(anna);
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ id: await uuid(), household_id: wg, paid_by: pBen, bought_on: '2026-12-03', chain: 'rewe', total_cents: 100, source: 'bon', items: [item('A', 100)] })],
    /nicht mehr in der Gruppe/, 'Ehemaliger als neuer Zahler');
  await as(ben);
  assert.equal((await q(`select * from public.purchases where id = $1`, [wgBuy])).length, 0, 'Ehemaliger sieht die Gruppe nicht mehr');
});

await test('Ausgaben: Konto löschen – persönliches Buch weg, Gruppen-Einkauf bleibt mit Namen', async () => {
  await as(ben);
  await db.query(`select public.delete_my_account()`);
  await asSuper();
  assert.equal((await q(`select * from public.purchases where id = $1`, [benPrivate])).length, 0, 'persönliches Buch gelöscht');
  assert.equal((await q(`select * from public.purchases where id = $1`, [wgBuy])).length, 1, 'Gruppen-Einkauf bleibt');
  const p = await one(`select user_id, display_name from public.participants where id = $1`, [pBen]);
  assert.equal(p.user_id, null, 'Konto-Bezug weg');
  assert.equal(p.display_name, 'Ben', 'Name bleibt (Entscheidung E8)');
});

await test('Ausgaben: aktives Mitglied löscht Konto – danach kein neuer Eintrag mit ihm, alte bleiben', async () => {
  await db.query(`insert into private.signup_allowlist (email) values ('dora@example.org')`);
  const code = await newCode(anna, wg);
  const dora = await signUp('dora@example.org', { display_name: 'Dora', invite_code: code });
  await as(anna);
  const pDora = (await one(`select id from public.participants where user_id = $1`, [dora])).id;
  const old = await save(anna, { id: await uuid(), household_id: wg, paid_by: pDora, bought_on: '2026-12-02', chain: 'rewe', total_cents: 100, source: 'bon', items: [item('A', 100)] });
  await as(dora);
  await db.query(`select public.delete_my_account()`);
  await as(anna);
  assert.equal((await one(`select display_name from public.participants where id = $1`, [pDora])).display_name, 'Dora', 'Name bleibt');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ id: await uuid(), household_id: wg, paid_by: pDora, bought_on: '2026-12-03', chain: 'rewe', total_cents: 100, source: 'bon', items: [item('A', 100)] })],
    /nicht mehr in der Gruppe/, 'gelöschtes Konto als neuer Zahler');
  const r = await save(anna, { ...old, note: 'bleibt bearbeitbar' });
  assert.equal(r.paid_by, pDora, 'alter Einkauf mit Dora bleibt bearbeitbar');
});

await test('Ausgaben: Löschen ist endgültig, derselbe Bon lässt sich danach neu speichern', async () => {
  const id = await uuid();
  const p = { id, bought_on: '2026-12-02', chain: 'rewe', total_cents: 99, source: 'bon', items: [item('X', 99)] };
  await save(anna, p);
  await as(anna);
  await db.query(`select public.delete_purchase($1)`, [id]);
  await asSuper();
  assert.equal((await q(`select * from public.purchases where id = $1`, [id])).length, 0, 'Zeile weg, keine Beträge bleiben liegen');
  const again = await save(anna, p);
  assert.equal(again.id, id);
});

await test('Ausgaben: Positionen nur mit bekannten Feldern und begrenzter Größe', async () => {
  await as(anna);
  const base = { bought_on: '2026-12-02', chain: 'rewe', total_cents: 100, source: 'bon' };
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), items: [{ ...item('A', 100), extra: 'x'.repeat(1000) }] })], /Ungültige Position/, 'Zusatzfeld');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), items: [{ ...item('A', 100), quantity: { a: 1 } }] })], /Ungültige Position/, 'Menge als Objekt');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), note: 'x', blob: 'y'.repeat(70000), items: [item('A', 100)] })], /zu groß/, 'Größe');
});

// --- Ausgaben teilen (Phase 5 B) und universelle Bons --------------------------------
// Ben und Dora sind inzwischen weg; Eva kommt per Einladung in die WG.
let eva, pEva, splitBuy;
await test('Aufteilen: Position für mehrere Teilnehmer, nur aus der Gruppe', async () => {
  const code = await newCode(anna, wg);
  eva = await signUp('eva@example.org', { display_name: 'Eva', invite_code: code });
  await as(eva);
  pEva = (await one(`select id from public.participants where user_id = $1`, [eva])).id;
  splitBuy = await uuid();
  const base = { household_id: wg, paid_by: pAnna, bought_on: '2026-12-20', chain: 'rewe', total_cents: 300, source: 'bon',
    shares: { [pAnna]: 200, [pEva]: 100 }, split_version: 2 };
  const r = await save(anna, { ...base, id: splitBuy, items: [item('WEIN', 200, { for: [pAnna, pEva] }), item('KAESE', 100, { for: pAnna })] });
  assert.deepEqual(r.items[0].for, [pAnna, pEva], 'Liste gespeichert');
  assert.equal(r.items[1].for, pAnna, 'einzelner Teilnehmer wie bisher');
  await as(eva);
  assert.equal((await q(`select * from public.purchases where id = $1`, [splitBuy])).length, 1, 'Eva sieht ihn');
  await as(anna);
  const bad = async (forValue, pattern, label) =>
    fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...base, id: await uuid(), items: [item('A', 300, { for: forValue })] })], pattern, label);
  await bad([pAnna, pCarl], /nicht zur Gruppe/, 'fremder Teilnehmer in der Liste');
  await bad([], /Ungültige Position/, 'leere Liste');
  await bad([pAnna, pAnna], /Ungültige Position/, 'doppelte IDs');
  await bad(Array.from({ length: 51 }, () => pAnna), /Ungültige Position/, 'mehr als 50');
  await bad([pAnna, 5], /Ungültige Position/, 'Zahl in der Liste');
  await bad({ a: pAnna }, /Ungültige Position/, 'Objekt');
  await bad([pAnna, pBen], /nicht mehr in der Gruppe/, 'Ehemaliger neu in der Liste');
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ id: await uuid(), bought_on: '2026-12-20', chain: 'rewe', total_cents: 100, source: 'bon', items: [item('A', 100, { for: [pAnna] })] })],
    /persönlichen Buch/, 'Liste im persönlichen Buch');
});

await test('Aufteilen: Menge, Einheit, Preis je Einheit und Händler (z. B. Tanken)', async () => {
  const id = await uuid();
  const fuel = { id, bought_on: '2026-12-21', chain: 'other', merchant: '  Aral Bingen  ', total_cents: 7156, source: 'bon',
    items: [item('Super E10', 7156, { quantity: 40.01, unit: 'l', unit_price_mills: 1789 })] };
  const r = await save(anna, fuel);
  assert.equal(r.merchant, 'Aral Bingen', 'getrimmt gespeichert');
  assert.equal(r.items[0].unit, 'l');
  assert.equal(r.items[0].unit_price_mills, 1789);
  assert.equal(r.items[0].quantity, 40.01);
  await as(anna);
  assert.equal((await one(`select merchant from public.purchases where id = $1`, [id])).merchant, 'Aral Bingen');
  // Alte App schickt kein merchant: Name bleibt; neue App mit leerem Namen löscht ihn
  const { merchant, ...old } = fuel;
  assert.equal((await save(anna, { ...old, note: 'alt' })).merchant, 'Aral Bingen', 'fehlendes Feld lässt den Namen stehen');
  assert.equal((await save(anna, { ...fuel, merchant: '' })).merchant, null, 'leer löscht');
  await as(anna);
  const bad = async (p, pattern, label) => fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify({ ...fuel, id: await uuid(), ...p })], pattern, label);
  const pos = (extra) => ({ items: [item('Super E10', 7156, extra)] });
  await bad({ merchant: 'x'.repeat(61) }, /zu lang/, 'Händler > 60');
  await bad({ merchant: 5 }, /Ungültiger Händler/, 'Händler als Zahl');
  await bad(pos({ unit: 'gallone' }), /Ungültige Position/, 'Einheit');
  await bad(pos({ unit: 5 }), /Ungültige Position/, 'Einheit als Zahl');
  await bad(pos({ unit_price_mills: 1.5 }), /Ungültige Position/, 'Preis je Einheit nicht ganzzahlig');
  await bad(pos({ unit_price_mills: -1 }), /Ungültige Position/, 'Preis je Einheit negativ');
  await bad(pos({ unit_price_mills: 100000001 }), /Ungültige Position/, 'Preis je Einheit zu groß');
  await bad(pos({ unit_price_mills: '1789' }), /Ungültige Position/, 'Preis je Einheit als Text');
  await bad(pos({ quantity: 100001 }), /Ungültige Position/, 'Menge zu groß');
  await bad(pos({ quantity: -1 }), /Ungültige Position/, 'Menge negativ');
  // Alte Payload ohne neue Felder geht weiter
  const plain = await save(anna, { id: await uuid(), household_id: wg, paid_by: pEva, bought_on: '2026-12-21', chain: 'lidl', total_cents: 99, source: 'bon', items: [item('BROT', 99, { for: pEva })] });
  assert.equal(plain.merchant, null);
  assert.equal(plain.paid_by, pEva);
});

let settle;
await test('Ausgleich: Mitglieder speichern und sehen, Fremde nicht', async () => {
  settle = await uuid();
  const p = { id: settle, household_id: wg, from_participant: pEva, to_participant: pAnna, amount_cents: 1250, settled_on: '2026-12-22', note: ' Bar ' };
  await as(eva);
  const r = (await one(`select public.save_settlement($1::jsonb) as r`, [JSON.stringify(p)])).r;
  assert.equal(r.amount_cents, 1250);
  assert.equal(r.note, 'Bar');
  assert.equal(r.created_by, eva, 'Stempel vom Server');
  await as(anna);
  assert.equal((await q(`select * from public.settlements where id = $1`, [settle])).length, 1, 'anderes Mitglied sieht ihn');
  const r2 = (await one(`select public.save_settlement($1::jsonb) as r`, [JSON.stringify({ ...r, amount_cents: 1300, created_by: anna })])).r;
  assert.equal(r2.amount_cents, 1300, 'Zeile zurückschicken ändert');
  assert.equal(r2.created_by, eva, 'created_by nicht änderbar');
  assert.equal((await q(`select * from public.settlements where id = $1`, [settle])).length, 1, 'nicht verdoppelt');

  await as(carl);
  assert.equal((await q(`select * from public.settlements`)).length, 0, 'Fremder sieht nichts');
  await fails(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ ...p, id: await uuid() })], /Kein Mitglied/, 'Fremder in fremde Gruppe');
  await fails(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ ...p, household_id: carlHome, from_participant: pCarl, to_participant: pAnna })],
    /Kein Zugriff/, 'Fremder hängt fremden Ausgleich um');
  await fails(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ ...p, id: await uuid(), household_id: carlHome, from_participant: pCarl, to_participant: pAnna })],
    /nicht zur Gruppe/, 'Teilnehmer aus fremder Gruppe');
  await fails(`insert into public.settlements (id, household_id, from_participant, to_participant, amount_cents, settled_on) values (gen_random_uuid(), $1, $2, $3, 1, '2026-12-22')`,
    [carlHome, pCarl, pCarl], /permission denied/, 'direktes Insert');
  await as(anna);
  await fails(`insert into public.settlements (id, household_id, from_participant, to_participant, amount_cents, settled_on) values (gen_random_uuid(), $1, $2, $3, 1, '2026-12-22')`,
    [wg, pAnna, pEva], /permission denied/, 'direktes Insert als Mitglied');
  await fails(`update public.settlements set amount_cents = 1 where id = $1`, [settle], /permission denied/, 'direktes Update');
  await fails(`delete from public.settlements where id = $1`, [settle], /permission denied/, 'direktes Delete');
  const bad = async (x, pattern, label) => fails(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ ...p, id: await uuid(), ...x })], pattern, label);
  await bad({ to_participant: pEva }, /gleich/, 'an sich selbst');
  await bad({ amount_cents: 0 }, /Betrag/, 'Betrag 0');
  await bad({ amount_cents: 10000001 }, /Betrag/, 'Betrag zu groß');
  await bad({ amount_cents: 1.5 }, /Betrag/, 'Betrag nicht ganzzahlig');
  await bad({ amount_cents: '100' }, /Betrag/, 'Betrag als Text');
  await bad({ to_participant: pCarl }, /nicht zur Gruppe/, 'fremder Empfänger');
  await bad({ note: 'x'.repeat(201) }, /zu lang/, 'Notiz');
  await bad({ hack: 1 }, /Ungültiger Ausgleich/, 'Zusatzfeld');
  await bad({ settled_on: '2019-12-31' }, /check constraint/, 'Datum');
  await bad({ blob: 'y'.repeat(5000) }, /zu groß/, 'Größe');

  await asAnon();
  await fails(`select * from public.settlements`, [], /permission denied/, 'anon liest');
  await fails(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ ...p, id: await uuid() })], /permission denied/, 'anon speichert');
  await fails(`select public.delete_settlement($1)`, [settle], /permission denied/, 'anon löscht');
});

await test('Ausgleich: Ehemalige bleiben, Löschen nur für Mitglieder', async () => {
  // Ben ist weg (Konto gelöscht), alte Schulden mit ihm lassen sich trotzdem ausgleichen
  const withBen = await uuid();
  await as(anna);
  const r = (await one(`select public.save_settlement($1::jsonb) as r`,
    [JSON.stringify({ id: withBen, household_id: wg, from_participant: pBen, to_participant: pAnna, amount_cents: 2398, settled_on: '2026-12-23' })])).r;
  assert.equal(r.from_participant, pBen);

  await as(eva);
  await db.query(`select public.leave_household($1)`, [wg]);
  await as(anna);
  assert.equal((await q(`select * from public.settlements where from_participant = $1`, [pEva])).length, 1, 'Ausgleich mit Eva bleibt');
  const s = (await one(`select to_jsonb(s) as r from public.settlements s where id = $1`, [settle])).r;
  assert.equal((await one(`select public.save_settlement($1::jsonb) as r`, [JSON.stringify({ ...s, note: 'nach Auszug' })])).r.note, 'nach Auszug');
  const old = (await one(`select to_jsonb(p) as r from public.purchases p where id = $1`, [splitBuy])).r;
  assert.deepEqual((await save(anna, { ...old, note: 'nach Evas Auszug' })).items[0].for, [pAnna, pEva], 'Liste mit Ehemaliger bleibt bearbeitbar');
  await as(eva);
  assert.equal((await q(`select * from public.settlements`)).length, 0, 'Ehemalige sieht die Gruppe nicht mehr');
  await db.query(`select public.delete_settlement($1)`, [settle]);
  await as(carl);
  await db.query(`select public.delete_settlement($1)`, [settle]);
  await db.query(`select public.delete_settlement($1)`, [await uuid()]);
  await asSuper();
  assert.equal((await q(`select * from public.settlements where id = $1`, [settle])).length, 1, 'Fremde löschen nichts');
  await as(anna);
  await db.query(`select public.delete_settlement($1)`, [settle]);
  await db.query(`select public.delete_settlement($1)`, [withBen]);
  assert.equal((await q(`select * from public.settlements`)).length, 0, 'Mitglied löscht endgültig');
});

// --- Gruppenrechte (Entscheidung Magnus 25.12.) ---------------------------------------
// In der WG ist nur noch Anna (Gründerin); Fritz und Gina kommen per Einladung dazu.
let fritz, gina, pFritz, pGina, annaBuy, fritzBuy;
const wgBuy2 = (id, paid, extra = {}) => ({ id, household_id: wg, paid_by: paid, bought_on: '2026-12-25', chain: 'rewe',
  total_cents: 500, source: 'bon', items: [item('KUCHEN', 500)], ...extra });
const rpc = (sql, params) => db.query(sql, params);

await test('Gruppenrechte: Standard „alle“ wie bisher, nur der Gründer stellt um', async () => {
  const code = await newCode(anna, wg, 2);
  fritz = await signUp('fritz@example.org', { display_name: 'Fritz', invite_code: code });
  gina = await signUp('gina@example.org', { display_name: 'Gina', invite_code: code });
  await as(fritz);
  pFritz = (await one(`select id from public.participants where household_id = $1 and user_id = $2`, [wg, fritz])).id;
  pGina = (await one(`select id from public.participants where household_id = $1 and user_id = $2`, [wg, gina])).id;
  // Mitglieder lesen Modus und Admin-Flags (App: household_members → role, is_admin, households(expense_mode))
  const rows = await q(`select m.user_id, m.role, m.is_admin, h.expense_mode from public.household_members m
                        join public.households h on h.id = m.household_id where m.household_id = $1`, [wg]);
  assert.equal(rows.length, 3);
  assert.ok(rows.every((r) => r.is_admin === false && r.expense_mode === 'all'), 'Standard: alle, keine Admins');

  annaBuy = await uuid();
  await save(anna, wgBuy2(annaBuy, pAnna));
  const r = await save(fritz, wgBuy2(annaBuy, pGina, { note: 'Fritz ändert' }));
  assert.equal(r.paid_by, pGina, 'Modus „alle“: Mitglied ändert fremden Einkauf und Zahler');

  await as(fritz);
  await fails(`select public.set_expense_mode($1, 'admins')`, [wg], /Nur der Gründer/, 'Mitglied stellt Modus um');
  await fails(`select public.set_member_admin($1, $2, true)`, [wg, fritz], /Nur der Gründer/, 'Mitglied macht sich zum Admin');
  await fails(`update public.households set expense_mode = 'admins' where id = $1`, [wg], /permission denied/, 'Modus direkt');
  await fails(`update public.household_members set is_admin = true where user_id = $1`, [fritz], /permission denied/, 'Admin direkt');
  await as(carl);
  await fails(`select public.set_expense_mode($1, 'admins')`, [wg], /Nur der Gründer/, 'Fremder stellt Modus um');
  await fails(`select public.set_member_admin($1, $2, true)`, [wg, fritz], /Nur der Gründer/, 'Fremder ernennt Admin');
  await fails(`select private.is_household_admin($1, $2)`, [wg, carl], /permission denied/, 'Helfer intern');
  await asAnon();
  await fails(`select public.set_expense_mode($1, 'admins')`, [wg], /permission denied/, 'anon Modus');
  await fails(`select public.set_member_admin($1, $2, true)`, [wg, fritz], /permission denied/, 'anon Admin');

  await as(anna);
  await fails(`select public.set_expense_mode($1, 'egal')`, [wg], /Ungültiger Modus/, 'unbekannter Modus');
  await fails(`select public.set_expense_mode($1, null)`, [wg], /Ungültiger Modus/, 'Modus leer');
  await fails(`select public.set_member_admin($1, $2, false)`, [wg, anna], /immer Admin/, 'Gründer herabstufen');
  await fails(`select public.set_member_admin($1, $2, true)`, [wg, carl], /Kein Mitglied/, 'Fremden ernennen');
  await rpc(`select public.set_expense_mode($1, 'admins')`, [wg]);
  await as(fritz);
  assert.equal((await one(`select expense_mode from public.households where id = $1`, [wg])).expense_mode, 'admins');
  await asSuper();
  assert.equal((await one(`select expense_mode from public.households where id = $1`, [carlHome])).expense_mode, 'all', 'andere Gruppe bleibt');
});

await test('Gruppenrechte: Modus „admins“ – Mitglieder nur eigene, selbst bezahlte Einkäufe', async () => {
  fritzBuy = await uuid();
  assert.equal((await save(fritz, wgBuy2(fritzBuy, pFritz, { items: [item('KUCHEN', 500, { for: [pFritz, pAnna] })] }))).paid_by, pFritz, 'selbst bezahlt geht');
  await as(fritz);
  const s = (p) => [JSON.stringify(p)];
  await fails(`select public.save_purchase($1::jsonb)`, s(wgBuy2(await uuid(), pAnna)), /jemand anderes bezahlt/, 'neu mit fremdem Zahler');
  await fails(`select public.save_purchase($1::jsonb)`, s(wgBuy2(annaBuy, pFritz)), /fremde Einkäufe ändern/, 'fremden Einkauf ändern');
  await fails(`select public.save_purchase($1::jsonb)`, s(wgBuy2(annaBuy, pGina, { note: 'x' })), /fremde Einkäufe ändern/, 'fremden Einkauf ändern, Zahler gleich');
  await fails(`select public.delete_purchase($1)`, [annaBuy], /fremde Einkäufe löschen/, 'fremden Einkauf löschen');
  await fails(`select public.save_purchase($1::jsonb)`, s(wgBuy2(fritzBuy, pAnna)), /jemand anderes bezahlt/, 'eigenen auf fremden Zahler');
  assert.equal((await save(fritz, wgBuy2(fritzBuy, pFritz, { note: 'eigener' }))).note, 'eigener', 'eigenen ändern');
  const gone = await uuid();
  await save(fritz, wgBuy2(gone, pFritz));
  await as(fritz);
  await rpc(`select public.delete_purchase($1)`, [gone]);
  assert.equal((await q(`select * from public.purchases where id = $1`, [gone])).length, 0, 'eigenen löschen');
  // Persönliches Buch ist nicht betroffen
  const own = await save(fritz, { id: await uuid(), bought_on: '2026-12-25', chain: 'lidl', total_cents: 99, source: 'bon', items: [item('BROT', 99)] });
  assert.equal(own.owner_user, fritz);
  // Fremde IDs bleiben still ignoriert
  await as(carl);
  await rpc(`select public.delete_purchase($1)`, [annaBuy]);

  // Gründerin darf alles
  assert.equal((await save(anna, wgBuy2(fritzBuy, pGina))).paid_by, pGina, 'Gründerin ändert fremden Einkauf');
  assert.equal((await save(anna, wgBuy2(await uuid(), pGina))).paid_by, pGina, 'Gründerin trägt fremden Zahler ein');
  await asSuper();
  assert.equal((await q(`select * from public.purchases where id = $1`, [annaBuy])).length, 1, 'fremder Einkauf noch da');
});

await test('Gruppenrechte: Gründer ernennt Admins und nimmt es zurück', async () => {
  await as(anna);
  await rpc(`select public.set_member_admin($1, $2, true)`, [wg, fritz]);
  await as(gina);
  const flags = await q(`select user_id, is_admin from public.household_members where household_id = $1`, [wg]);
  assert.equal(flags.find((r) => r.user_id === fritz).is_admin, true, 'Mitglieder sehen Admins');
  assert.equal(flags.find((r) => r.user_id === gina).is_admin, false);
  assert.equal((await save(fritz, wgBuy2(annaBuy, pAnna, { note: 'Admin' }))).note, 'Admin', 'Admin ändert fremden Einkauf');
  assert.equal((await save(fritz, wgBuy2(await uuid(), pGina))).paid_by, pGina, 'Admin trägt fremden Zahler ein');
  await as(fritz);
  await fails(`select public.set_member_admin($1, $2, true)`, [wg, gina], /Nur der Gründer/, 'Admin ernennt nicht');
  await fails(`select public.set_expense_mode($1, 'all')`, [wg], /Nur der Gründer/, 'Admin stellt nicht um');
  await as(gina);
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify(wgBuy2(annaBuy, pGina))], /fremde Einkäufe ändern/, 'Mitglied weiter nicht');

  await as(anna);
  await rpc(`select public.set_member_admin($1, $2, false)`, [wg, fritz]);
  await as(fritz);
  assert.equal((await one(`select is_admin from public.household_members where user_id = $1`, [fritz])).is_admin, false);
  await fails(`select public.save_purchase($1::jsonb)`, [JSON.stringify(wgBuy2(annaBuy, pFritz))], /fremde Einkäufe ändern/, 'zurückgenommen');
});

await test('Gruppenrechte: Ausgleiche nur Beteiligte oder Admins, in jedem Modus', async () => {
  const st = (id, from, to, extra = {}) => JSON.stringify({ id, household_id: wg, from_participant: from, to_participant: to,
    amount_cents: 500, settled_on: '2026-12-25', ...extra });
  const s1 = await uuid();
  const s2 = await uuid();
  for (const mode of ['admins', 'all']) {
    await as(anna);
    await rpc(`select public.set_expense_mode($1, $2)`, [wg, mode]);
    await as(gina);
    await fails(`select public.save_settlement($1::jsonb)`, [st(await uuid(), pFritz, pAnna)], /Nur Beteiligte oder Admins/, `unbeteiligt legt an (${mode})`);
  }
  await as(fritz);
  await rpc(`select public.save_settlement($1::jsonb)`, [st(s1, pFritz, pAnna)]);
  await rpc(`select public.save_settlement($1::jsonb)`, [st(s1, pFritz, pAnna, { amount_cents: 600 })]);
  await fails(`select public.save_settlement($1::jsonb)`, [st(s1, pGina, pAnna)], /Nur Beteiligte oder Admins/, 'Beteiligter schiebt es anderen zu (neue Zeile)');
  await as(gina);
  await fails(`select public.save_settlement($1::jsonb)`, [st(s1, pGina, pAnna)], /Nur Beteiligte oder Admins/, 'Unbeteiligter zieht es an sich (alte Zeile)');
  await fails(`select public.save_settlement($1::jsonb)`, [st(s1, pFritz, pAnna, { amount_cents: 1 })], /Nur Beteiligte oder Admins/, 'Unbeteiligter ändert');
  await fails(`select public.delete_settlement($1)`, [s1], /Nur Beteiligte oder Admins/, 'Unbeteiligter löscht');
  // Gründerin und Admins dürfen auch unbeteiligt
  await as(anna);
  await rpc(`select public.save_settlement($1::jsonb)`, [st(s2, pFritz, pGina)]);
  await rpc(`select public.set_member_admin($1, $2, true)`, [wg, gina]);
  await as(gina);
  await rpc(`select public.save_settlement($1::jsonb)`, [st(s1, pFritz, pAnna, { amount_cents: 700 })]);
  await as(anna);
  await rpc(`select public.set_member_admin($1, $2, false)`, [wg, gina]);
  await as(fritz);
  await rpc(`select public.delete_settlement($1)`, [s1]);
  await as(gina);
  await rpc(`select public.delete_settlement($1)`, [s2]);
  assert.equal((await q(`select * from public.settlements where household_id = $1`, [wg])).length, 0, 'Beteiligte löschen');
});

await test('Gruppenrechte: Konto löschen und Austritt gehen auch im Modus „admins“', async () => {
  await as(anna);
  await rpc(`select public.set_expense_mode($1, 'admins')`, [wg]);
  const ginaBuy = await uuid();
  await save(gina, wgBuy2(ginaBuy, pGina));
  await save(anna, wgBuy2(ginaBuy, pAnna, { note: 'von Anna' }));
  await as(gina);
  await rpc(`select public.save_settlement($1::jsonb)`, [JSON.stringify({ id: await uuid(), household_id: wg, from_participant: pGina, to_participant: pAnna, amount_cents: 100, settled_on: '2026-12-25' })]);
  await rpc(`select public.delete_my_account()`);
  await as(fritz);
  await rpc(`select public.leave_household($1)`, [wg]);
  await asSuper();
  const row = await one(`select created_by, paid_by from public.purchases where id = $1`, [ginaBuy]);
  assert.equal(row.created_by, null, 'Konto weg, Einkauf bleibt');
  assert.equal((await q(`select * from public.settlements where from_participant = $1`, [pGina])).length, 1, 'Ausgleich bleibt');
  await as(anna);
  await rpc(`select public.set_expense_mode($1, 'all')`, [wg]);
  await asSuper();
  await db.query(`delete from public.settlements where household_id = $1`, [wg]);
});

await test('Karten-Tageslimit: nur die Funktion zählt, Grenzen je Konto und gesamt', async () => {
  // Konten, die hier noch existieren (frühere Tests löschen welche)
  await asSuper();
  const [a, b, c] = (await q(`select id from auth.users order by created_at limit 3`)).map((r) => r.id);
  assert.ok(c, 'drei Konten vorhanden');
  const quota = (u, kind, userLimit, total) =>
    one(`select public.use_map_quota($1, $2, $3, $4) as r`, [u, kind, userLimit, total]).then((x) => x.r);

  // Konten und anon: weder zählen noch lesen noch schreiben
  for (const who of [a, null]) {
    if (who) await as(who); else await asAnon();
    await fails(`select public.use_map_quota($1, 'matrix', 1000, 1000)`, [a], /permission denied/, 'RPC ohne service_role');
    await fails(`select * from public.map_api_usage`, [], /permission denied/, 'lesen');
    await fails(`insert into public.map_api_usage (day, kind, user_id, calls) values (current_date, 'matrix', $1, -100)`, [a], /permission denied/, 'Gutschrift');
  }

  await asSuper();
  await db.exec(`set role service_role;`);
  // Konto-Grenze 2: zwei Aufrufe gehen, der dritte nicht
  assert.equal((await quota(b, 'matrix', 2, 100)).ok, true);
  assert.equal((await quota(b, 'matrix', 2, 100)).used, 2);
  assert.deepEqual(await quota(b, 'matrix', 2, 100), { ok: false, reason: 'user', used: 2, limit: 2 });
  // Andere Art und anderes Konto zählen getrennt
  assert.equal((await quota(b, 'geocode', 2, 100)).ok, true);
  assert.equal((await quota(a, 'matrix', 2, 100)).ok, true);
  // Gesamtgrenze: 3 Matrix-Aufrufe heute, bei Gesamt 3 ist Schluss auch für frische Konten
  assert.deepEqual(await quota(c, 'matrix', 5, 3), { ok: false, reason: 'total', used: 0, limit: 5 });
  await fails(`select public.use_map_quota($1, 'route', 5, 5)`, [b], /invalid quota request/, 'unbekannte Art');
  await fails(`select public.use_map_quota(null, 'matrix', 5, 5)`, [], /invalid quota request/, 'ohne Konto');
  await fails(`select public.use_map_quota($1, 'matrix', -1, 5)`, [b], /invalid quota limits/, 'negative Grenze');
  // abgelehnte Aufrufe zählen nicht hoch
  await asSuper();
  const rows = await q(`select user_id, kind, calls from public.map_api_usage order by calls desc, kind`);
  assert.equal(rows.reduce((s, r) => s + r.calls, 0), 4);
  // Konto löschen räumt die Zähler mit ab (on delete cascade), hier nur Bestand prüfen
  await db.query(`delete from public.map_api_usage`);
});

await test('Kettenangebote: lesen nur angemeldet und nur frisch (24 h), schreiben nur die Funktion', async () => {
  await asSuper();
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  await db.exec(`set role service_role;`);
  await db.query(`insert into public.chain_offers (id, retailer, name, price_cents, fetched_at) values
    ('frisch', 'aldi_sued', 'Pizza', 399, now() - interval '2 hours'),
    ('alt', 'aldi_sued', 'Brot', 129, now() - interval '25 hours')`);
  await db.query(`insert into public.chain_offer_runs (counts) values ('{"aldi_sued": 2}')`);
  await fails(`insert into public.chain_offers (id, retailer, name, source) values ('x', 'aldi_sued', 'X', 'marktguru')`, [], /check constraint/, 'nur Quelle prijsprofeet');
  await fails(`insert into public.chain_offers (id, retailer, name) values ('y', 'ALDI; drop', 'X')`, [], /check constraint/, 'Kettenname');

  await as(a);
  assert.deepEqual((await q(`select id from public.chain_offers`)).map((r) => r.id), ['frisch'], 'älter als 24 h unsichtbar');
  await fails(`insert into public.chain_offers (id, retailer, name) values ('z', 'aldi_sued', 'Fake')`, [], /permission denied/, 'Konto schreibt');
  await fails(`update public.chain_offers set price_cents = 1`, [], /permission denied/, 'Konto ändert');
  await fails(`delete from public.chain_offers`, [], /permission denied/, 'Konto löscht');
  await fails(`select * from public.chain_offer_runs`, [], /permission denied/, 'Protokoll');

  await asAnon();
  await fails(`select * from public.chain_offers`, [], /permission denied/, 'anon: kein öffentlicher Feed');
  await fails(`select * from public.chain_offer_runs`, [], /permission denied/, 'anon Protokoll');

  await asSuper();
  await db.query(`delete from public.chain_offers`);
  await db.query(`delete from public.chain_offer_runs`);
});

await test('Prospekt-Angebote: Konten lesen nur Gültiges, schreiben nur der Server, Ersetzen ganz oder gar nicht', async () => {
  await asSuper();
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  const day = (n) => new Date(Date.now() + n * 86_400_000).toISOString().slice(0, 10);
  const offer = (name, extra = {}) => ({ name, price_cents: 199, valid_from: day(-2), valid_until: day(3), ...extra });
  const replace = `select public.replace_leaflet_offers($1, $2::jsonb) as n`;
  await db.exec(`set role service_role;`);
  const four = ['A', 'B', 'C', 'D'].map((n) => offer(n));
  assert.equal((await one(replace, ['lidl', JSON.stringify([...four, offer('alt', { valid_until: day(-3), valid_from: null })])])).n, 4, 'Abgelaufenes zählt nicht');
  assert.equal((await one(replace, ['penny', JSON.stringify([offer('P')])])).n, 1);
  await fails(replace, ['lidl', JSON.stringify([offer('nur eins')])], /leaflet_offers_incomplete/, 'Mengeneinbruch');
  await fails(replace, ['lidl', '[]'], /leaflet_offers_incomplete/, 'leere Lieferung');
  await fails(replace, ['lidl', JSON.stringify([...four, offer('X', { price_cents: null })])], /check constraint/, 'ohne Preis');
  assert.equal((await one(`select count(*)::int as n from public.leaflet_offers where retailer = 'lidl'`)).n, 4, 'alter Stand bleibt');
  assert.equal((await one(replace, ['lidl', JSON.stringify([offer('E'), offer('F', { price_cents: null, app_price_cents: 99 })])])).n, 2);
  await asSuper();
  await db.query(`insert into public.leaflet_offers (retailer, name, price_cents, valid_until) values ('lidl', 'vorbei', 1, current_date - 3)`);

  await as(a);
  assert.deepEqual((await q(`select name from public.leaflet_offers order by name`)).map((r) => r.name), ['E', 'F', 'P'], 'ersetzt je Kette, Abgelaufenes unsichtbar');
  await fails(`insert into public.leaflet_offers (retailer, name, price_cents, valid_until) values ('lidl', 'Fake', 1, current_date)`, [], /permission denied/, 'Konto schreibt');
  await fails(`update public.leaflet_offers set price_cents = 1`, [], /permission denied/, 'Konto ändert');
  await fails(`delete from public.leaflet_offers`, [], /permission denied/, 'Konto löscht');
  await fails(replace, ['lidl', '[]'], /permission denied/, 'Konto ersetzt');
  await asAnon();
  await fails(`select * from public.leaflet_offers`, [], /permission denied/, 'anon liest');
  await fails(replace, ['lidl', '[]'], /permission denied/, 'anon ersetzt');

  await asSuper();
  assert.equal((await one(`select private.cleanup_old_data() as r`)).r.leaflet_offers, 1, 'Aufräumen löscht Abgelaufenes');
  await db.query(`delete from public.leaflet_offers`);
});

await test('Bon-Postfach: nur eigene Bons lesen/löschen, Code nur über RPC, einliefern nur die Funktion', async () => {
  await asSuper();
  const [a, b] = (await q(`select id from auth.users order by created_at limit 2`)).map((r) => r.id);

  await as(a);
  const codeA = (await q(`select public.my_receipt_inbox_code() as c`))[0].c;
  assert.match(codeA, /^[a-f0-9]{12}$/);
  assert.equal((await q(`select public.my_receipt_inbox_code() as c`))[0].c, codeA, 'bleibt gleich');
  const renewed = (await q(`select public.my_receipt_inbox_code(true) as c`))[0].c;
  assert.notEqual(renewed, codeA, 'neu erzeugt');
  assert.deepEqual((await q(`select code from public.receipt_inbox_codes`)).map((r) => r.code), [renewed], 'nur eigener Code');
  await fails(`insert into public.receipt_inbox_codes (user_id, code) values ($1, 'aaaaaaaaaaaa')`, [b], /permission denied/, 'Code für andere setzen');
  await fails(`update public.receipt_inbox_codes set code = 'bbbbbbbbbbbb'`, [], /permission denied/, 'Code ändern');
  await fails(`insert into public.receipt_inbox (user_id, pdf_base64) values ($1, 'JVBERi0xLjQ=')`, [a], /permission denied/, 'selbst einliefern');

  await as(b);
  await q(`select public.my_receipt_inbox_code()`);
  assert.equal((await q(`select code from public.receipt_inbox_codes`)).length, 1, 'b sieht nur seinen Code');

  await db.exec(`set role service_role;`);
  await db.query(`insert into public.receipt_inbox (user_id, filename, pdf_base64) values ($1, 'a.pdf', 'JVBERi0xLjQ='), ($2, 'b.pdf', 'JVBERi0xLjQ=')`, [a, b]);
  await fails(`insert into public.receipt_inbox (user_id, pdf_base64) values ($1, 'x')`, [a], /check constraint/, 'zu kurz');

  await as(a);
  assert.deepEqual((await q(`select filename from public.receipt_inbox`)).map((r) => r.filename), ['a.pdf'], 'nur eigene Bons');
  await fails(`update public.receipt_inbox set filename = 'x'`, [], /permission denied/, 'ändern');
  await q(`delete from public.receipt_inbox`);
  await as(b);
  assert.equal((await q(`select 1 from public.receipt_inbox`)).length, 1, 'a löscht nicht bei b');

  await asAnon();
  await fails(`select * from public.receipt_inbox`, [], /permission denied/, 'anon Bons');
  await fails(`select * from public.receipt_inbox_codes`, [], /permission denied/, 'anon Codes');
  await fails(`select public.my_receipt_inbox_code()`, [], /permission denied/, 'anon RPC');

  await asSuper();
  await db.query(`delete from public.receipt_inbox`);
  await db.query(`delete from public.receipt_inbox_codes`);
});

await test('Gemeinschaftspreise: nur mit Einwilligung, gelesen nur gebündelt ab 2 Konten, Widerruf löscht', async () => {
  await asSuper();
  // Viertes Konto ohne Einladungs-Trigger (nur für diesen Test)
  await db.exec(`set session_replication_role = replica;`);
  await db.query(`insert into auth.users (email, email_confirmed_at) values ('preise4@example.org', now())`);
  await db.exec(`set session_replication_role = origin;`);
  const users = (await q(`select id from auth.users order by created_at limit 4`)).map((r) => r.id);
  assert.ok(users.length >= 4, 'braucht 4 Konten');
  const [a, b, c, d] = users;
  const day = (await one(`select current_date::text as d`)).d;
  const item = (price, extra = {}) => JSON.stringify([{ product_id: 'milch-1', chain: 'rewe', price_cents: price, observed_on: day, region: '55', ...extra }]);

  // Direkt an die Tabellen kommt niemand
  await as(a);
  await fails(`select * from public.community_prices`, [], /permission denied/, 'Tabelle lesen');
  await fails(`insert into public.community_prices (user_id, product_id, chain, price_cents, observed_on) values ($1, 'x', 'rewe', 1, current_date)`, [a], /permission denied/, 'Tabelle schreiben');
  await fails(`select * from public.price_sharing_consent`, [], /permission denied/, 'Einwilligungen lesen');

  // Ohne Einwilligung kein Teilen
  assert.equal((await one(`select public.price_sharing_enabled() as e`)).e, false);
  await fails(`select public.share_observed_prices($1::jsonb)`, [item(129)], /no consent/, 'ohne Einwilligung');
  await q(`select public.set_price_sharing(true)`);
  assert.equal((await one(`select public.price_sharing_enabled() as e`)).e, true);
  assert.equal((await one(`select public.share_observed_prices($1::jsonb) as n`, [item(129)])).n, 1);

  // Ein Konto allein: unsichtbar (kein Rückschluss auf einen Einkauf)
  assert.equal((await q(`select * from public.community_prices()`)).length, 0, 'k-Anonymität');

  await as(b);
  await q(`select public.set_price_sharing(true)`);
  // Unsinn wird übersprungen: Format, Datum, Preis
  const junk = JSON.stringify([
    { product_id: 'Milch; drop', chain: 'rewe', price_cents: 100, observed_on: day },
    { product_id: 'milch-1', chain: 'rewe', price_cents: 0, observed_on: day },
    { product_id: 'milch-1', chain: 'rewe', price_cents: 100, observed_on: '2020-01-01' },
    { product_id: 'milch-1', chain: 'rewe', price_cents: 'abc', observed_on: day },
  ]);
  assert.equal((await one(`select public.share_observed_prices($1::jsonb) as n`, [junk])).n, 0);
  assert.equal((await one(`select public.share_observed_prices($1::jsonb) as n`, [item(139)])).n, 1);
  const rows = await q(`select * from public.community_prices()`);
  assert.equal(rows.length, 1);
  assert.deepEqual({ ...rows[0], last_seen: undefined }, { product_id: 'milch-1', chain: 'rewe', median_cents: 134, samples: 2, contributors: 2, last_seen: undefined });
  assert.ok(!('user_id' in rows[0]), 'ohne Konto');
  assert.deepEqual(await q(`select * from public.community_prices('10')`), rows, 'andere Region: bundesweiter Preis');

  // Ab 3 anderen Konten: Ausreißer (Faktor > 3) fliegt raus
  await as(c);
  await q(`select public.set_price_sharing(true)`);
  await q(`select public.share_observed_prices($1::jsonb)`, [item(135)]);
  await as(d);
  await q(`select public.set_price_sharing(true)`);
  assert.equal((await one(`select public.share_observed_prices($1::jsonb) as n`, [item(9999)])).n, 0, 'Ausreißer');
  assert.equal((await one(`select public.share_observed_prices($1::jsonb) as n`, [item(149)])).n, 1);

  // Widerruf löscht alles Eigene
  await as(a);
  await q(`select public.set_price_sharing(false)`);
  await asSuper();
  assert.equal((await one(`select count(*)::int as n from public.community_prices where user_id = $1`, [a])).n, 0);

  await asAnon();
  await fails(`select * from public.community_prices()`, [], /permission denied/, 'anon lesen');
  await fails(`select public.set_price_sharing(true)`, [], /permission denied/, 'anon Einwilligung');

  await asSuper();
  await db.query(`delete from public.community_prices`);
  await db.query(`delete from public.price_sharing_consent`);
  await db.query(`delete from auth.users where email = 'preise4@example.org'`);
});

await test('Offene Preise: lesen nur angemeldet und nur 30 Tage, schreiben nur die Funktion', async () => {
  await asSuper();
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  await db.exec(`set role service_role;`);
  await db.query(`insert into public.open_prices (id, product_code, chain, price_cents, observed_on) values
    (1, '4280001939547', 'lidl', 169, current_date - 2),
    (2, '4280001939547', 'lidl', 159, current_date - 40)`);
  await db.query(`insert into public.open_price_runs (stored) values (2)`);
  await fails(`insert into public.open_prices (id, product_code, chain, price_cents, observed_on) values (3, 'abc', 'lidl', 1, current_date)`, [], /check constraint/, 'EAN');

  await as(a);
  assert.deepEqual((await q(`select id from public.open_prices`)).map((r) => Number(r.id)), [1], 'nur 30 Tage');
  await fails(`insert into public.open_prices (id, product_code, chain, price_cents, observed_on) values (4, '4280001939547', 'lidl', 1, current_date)`, [], /permission denied/, 'Konto schreibt');
  await fails(`delete from public.open_prices`, [], /permission denied/, 'Konto löscht');
  await fails(`select * from public.open_price_runs`, [], /permission denied/, 'Protokoll');

  await asAnon();
  await fails(`select * from public.open_prices`, [], /permission denied/, 'anon');

  await asSuper();
  await db.query(`delete from public.open_prices`);
  await db.query(`delete from public.open_price_runs`);
});

const OBS = { product_code: '4280001939547', product_name: 'Skyr Natur', brand: 'Milbona', quantity: '500 g', chain: 'lidl', discounted: false };
/** Beobachtung für ingest_open_prices, ago = Tage zurück. */
async function obs(id, price_cents, ago, extra = {}) {
  const { d } = await one(`select (current_date - $1::int)::text as d`, [ago]);
  return { ...OBS, id, price_cents, observed_on: d, ...extra };
}
async function ingest(rows) {
  await asSuper();
  await db.exec(`set role service_role;`);
  const { r } = await one(`select public.ingest_open_prices($1::jsonb) as r`, [JSON.stringify(rows)]);
  await asSuper();
  return r;
}
async function currentPrices(user, have = null) {
  await as(user);
  const { r } = await one(`select public.current_prices($1) as r`, [have]);
  await asSuper();
  return r;
}
const cleanPrices = () => db.exec(`truncate open_data.price_history, open_data.current_prices, open_data.products, open_data.chains restart identity cascade;
  delete from public.open_prices; select open_data.refresh_version();`);

await test('Kompakte Preise: Tabellen für niemanden offen, Einspielen nur service_role, Lesen nur angemeldet', async () => {
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  await ingest([await obs(1, 169, 2)]);
  const tables = ['products', 'chains', 'current_prices', 'price_history', 'state'];
  const names = (await q(`select tablename from pg_tables where schemaname = 'open_data' and rowsecurity`)).map((r) => r.tablename);
  assert.deepEqual(names.sort(), [...tables].sort(), 'alle Tabellen mit RLS');

  for (const [who, login] of [['Konto', () => as(a)], ['anon', asAnon], ['service_role', async () => { await asSuper(); await db.exec(`set role service_role;`); }]]) {
    await login();
    for (const t of tables) {
      await fails(`select * from open_data.${t}`, [], /permission denied/, `${who} liest ${t}`);
      await fails(`delete from open_data.${t}`, [], /permission denied/, `${who} löscht ${t}`);
    }
    await fails(`insert into open_data.chains (key) values ('fake')`, [], /permission denied/, `${who} schreibt`);
    await fails(`select open_data.payload()`, [], /permission denied/, `${who} payload`);
    await fails(`select open_data.refresh_version()`, [], /permission denied/, `${who} Version`);
  }
  // Auch wer das Schema sehen dürfte, kommt nicht an die Tabellen
  await asSuper();
  await db.exec(`grant usage on schema open_data to authenticated;`);
  await as(a);
  for (const t of tables) await fails(`select * from open_data.${t}`, [], /permission denied/, `${t} mit Schema-Recht`);
  await asSuper();
  await db.exec(`revoke usage on schema open_data from authenticated;`);

  const rows = JSON.stringify([await obs(2, 1, 0)]);
  await as(a);
  await fails(`select public.ingest_open_prices($1::jsonb)`, [rows], /permission denied/, 'Konto spielt ein');
  await asAnon();
  await fails(`select public.ingest_open_prices($1::jsonb)`, [rows], /permission denied/, 'anon spielt ein');
  await fails(`select public.current_prices()`, [], /permission denied/, 'anon liest');
  await asSuper();
  await cleanPrices();
});

await test('Kompakte Preise: Migration übernimmt vorhandene offene Preise', async () => {
  const fresh = new PGlite();
  await fresh.exec(readFileSync(join(here, 'supabase_shim.sql'), 'utf8'));
  for (const f of readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort()) {
    if (f.startsWith('20261227000002')) {
      await fresh.exec(`insert into public.open_prices (id, product_code, product_name, chain, postcode, price_cents, observed_on) values
        (1, '4280001939547', 'Skyr Natur', 'lidl', '55411', 169, current_date - 2), (2, '4280001939547', null, 'lidl', null, 171, current_date - 3)`);
    }
    await fresh.exec(readFileSync(join(migrations, f), 'utf8'));
  }
  const { r } = (await fresh.query(`select public.current_prices() as r`)).rows[0];
  assert.deepEqual(r.p.map((p) => [p[0], p[4][0].slice(0, 3)]), [['4280001939547', [0, 169, 1]]], 'nur mit Namen');
  const old = (await fresh.query(`select id::int, postcode from public.open_prices order by id`)).rows;
  assert.deepEqual(old, [{ id: 1, postcode: '55411' }, { id: 2, postcode: null }], 'Rohpreise unangetastet');
  await fresh.close();
});

await test('Kompakte Preise: Antwortformat, Version nur bei neuem Inhalt', async () => {
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  const empty = await currentPrices(a);
  assert.deepEqual({ ...empty, v: '' }, { v: '', chains: [], p: [] });

  const rows = [
    await obs(1, 169, 2), await obs(2, 175, 5, { chain: 'aldi_sued' }),
    await obs(3, 99, 1, { product_code: '0011210002173', product_name: 'Möhren', brand: null, quantity: null }),
  ];
  await ingest(rows);
  const full = await currentPrices(a);
  assert.deepEqual(Object.keys(full).sort(), ['chains', 'p', 'v']);
  assert.deepEqual(full.chains, ['aldi_sued', 'lidl']);
  assert.deepEqual(full.p, [
    ['0011210002173', 'Möhren', null, null, [[1, 99, 1, rows[2].observed_on]]],
    ['4280001939547', 'Skyr Natur', 'Milbona', '500 g', [[0, 175, 1, rows[1].observed_on], [1, 169, 1, rows[0].observed_on]]],
  ], 'führende Null bleibt');
  assert.notEqual(full.v, empty.v);
  assert.deepEqual(await currentPrices(a, full.v), { v: full.v, same: true });
  assert.equal((await currentPrices(a, 'veraltet')).p.length, 2);

  // Gleicher Bestand noch einmal: keine Zeile neu geschrieben, Version gleich
  const stamp = `select (select string_agg(xmin::text || ctid::text, ',') from open_data.current_prices) || (select string_agg(xmin::text || ctid::text, ',') from open_data.products)
    || (select string_agg(xmin::text || ctid::text, ',') from open_data.state) || (select string_agg(xmin::text || ctid::text, ',') from public.open_prices) as s`;
  const before = (await one(stamp)).s;
  const again = await ingest(rows);
  assert.deepEqual([again.added, again.updated, again.removed, again.history, again.products], [0, 0, 0, 0, 0]);
  assert.equal((await one(stamp)).s, before, 'keine leeren Updates');
  assert.equal(again.version, full.v);

  // Neuer Name ändert die Version, zurück ergibt wieder die alte
  assert.notEqual((await ingest([{ ...rows[0], product_name: 'Skyr' }, rows[1], rows[2]])).version, full.v);
  assert.equal((await ingest(rows)).version, full.v);
  await cleanPrices();
});

await test('Kompakte Preise: Medianregel, Verlauf nur bei Änderung, Entfallenes weg', async () => {
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  const price = async () => (await currentPrices(a)).p[0]?.[4][0].slice(1, 3);
  const history = async () => (await q(`select price_cents from open_data.price_history order by changed_on`)).map((r) => r.price_cents);

  // Letzte 30 Tage bis zur jüngsten Beobachtung schlagen Älteres, Rabatt zählt nie
  const old = [await obs(1, 100, 100), await obs(2, 100, 99), await obs(3, 100, 98)];
  const fresh = [await obs(4, 150, 10), await obs(5, 161, 12), await obs(6, 200, 39)];
  await ingest([...old, ...fresh, await obs(7, 50, 1, { discounted: true })]);
  assert.deepEqual(await price(), [161, 3], 'Tag 10 bis 39 sind 30 Tage');
  await ingest([...old, fresh[0], fresh[1], await obs(6, 200, 40)]);
  assert.deepEqual(await price(), [156, 2], 'Tag 40 zählt nicht mehr, halbe Cent aufrunden');
  // Nichts aus dem letzten Monat: jüngster verfügbarer Zeitraum
  await ingest([...old, await obs(8, 300, 170)]);
  assert.deepEqual(await price(), [100, 3]);
  assert.deepEqual(await history(), [100], 'mehrere Änderungen am selben Tag = eine Zeile');

  // Verlauf an einem späteren Tag
  await db.query(`update open_data.price_history set changed_on = changed_on - 10`);
  await ingest([...old, await obs(9, 100, 97)]);
  assert.deepEqual(await price(), [100, 4]);
  assert.deepEqual(await history(), [100], 'gleicher Preis: kein Eintrag');
  await ingest([await obs(9, 120, 1)]);
  assert.deepEqual(await history(), [100, 120]);

  // Nur noch rabattiert: kein aktueller Preis, Verlauf bleibt, Rückkehr ohne neuen Eintrag
  await ingest([await obs(9, 120, 1, { discounted: true })]);
  assert.deepEqual((await currentPrices(a)).p, []);
  await ingest([await obs(9, 120, 1)]);
  assert.deepEqual(await history(), [100, 120]);

  // Zu alt, in der Zukunft oder leer: nie den Bestand leeren
  const v = (await currentPrices(a)).v;
  await db.exec(`set role service_role;`);
  await fails(`select public.ingest_open_prices('[]'::jsonb)`, [], /bad rows/, 'leer');
  await fails(`select public.ingest_open_prices(null)`, [], /bad rows/, 'null');
  await fails(`select public.ingest_open_prices($1::jsonb)`, [JSON.stringify([await obs(1, 1, 181), await obs(2, 1, -2)])], /no current rows/, 'außerhalb der 180 Tage');
  // Eine unzulässige Zeile verwirft alles (atomar)
  await fails(`select public.ingest_open_prices($1::jsonb)`, [JSON.stringify([await obs(20, 77, 1), await obs(21, 0, 1)])], /check constraint/, 'Preis 0');
  assert.equal((await currentPrices(a)).v, v);

  // Ältere App-Stände: nur die letzten 30 Tage in open_prices, Rabatt markiert
  await ingest([await obs(30, 100, 30), await obs(31, 100, 31), await obs(32, 90, 1, { discounted: true })]);
  assert.deepEqual((await q(`select id::int, discounted from public.open_prices order by id`)), [{ id: 30, discounted: false }, { id: 32, discounted: true }]);
  await cleanPrices();
});

await test('Gemeinschaftspreise: Region bevorzugt, sonst bundesweit, kein Rückschluss durch Abziehen', async () => {
  await asSuper();
  await db.exec(`set session_replication_role = replica;`);
  await db.query(`insert into auth.users (email, email_confirmed_at) select 'region' || n || '@example.org', now() from generate_series(1, 6) n`);
  await db.exec(`set session_replication_role = origin;`);
  const u = (await q(`select id from auth.users where email like 'region%' order by email`)).map((r) => r.id);
  // [Konto, Region, Preis]
  const setup = async (list) => {
    await asSuper();
    await db.query(`delete from public.community_prices`);
    for (const [n, region, cents] of list) {
      await db.query(`insert into public.community_prices (user_id, product_id, chain, region, price_cents, observed_on) values ($1, 'milch-1', 'rewe', $2, $3, current_date)`, [u[n], region, cents]);
    }
    await as(u[0]);
  };
  const get = async (region) => {
    const rows = await q(`select median_cents, contributors from public.community_prices($1)`, [region]);
    return rows.map((r) => [r.median_cents, r.contributors]);
  };

  // Je zwei Konten in zwei Regionen: jede sieht ihren Preis, andere bundesweit
  await setup([[0, '55', 100], [1, '55', 110], [2, '10', 200], [3, '10', 210]]);
  assert.deepEqual(await get('55'), [[105, 2]]);
  assert.deepEqual(await get('10'), [[205, 2]]);
  assert.deepEqual(await get('80'), [[155, 4]], 'Region ohne Meldung');
  assert.deepEqual(await get(null), [[155, 4]]);

  // Ein Konto in der Region: bundesweit, genauso wie eine leere Region
  await setup([[0, '55', 100], [1, '10', 200]]);
  assert.deepEqual(await get('55'), [[150, 2]]);
  assert.deepEqual(await get('80'), await get('55'), 'nicht zu unterscheiden');

  // Zwei in der Region, genau einer außerhalb: Abziehen ergäbe dessen Preis
  await setup([[0, '55', 100], [1, '55', 110], [2, '10', 999]]);
  for (const r of ['55', '10', '80', null]) assert.deepEqual(await get(r), [[110, 3]], `Region ${r}`);
  // ebenso über mehrere Regionen (55 und 10 zeigbar, übrig bliebe einer ohne Region)
  await setup([[0, '55', 100], [1, '55', 110], [2, '10', 200], [3, '10', 210], [4, null, 999]]);
  for (const r of ['55', '10', '80', null]) assert.deepEqual(await get(r), [[200, 5]], `Region ${r}`);
  // zwei übrig: Regionswerte wieder erlaubt
  await setup([[0, '55', 100], [1, '55', 110], [2, '10', 999], [3, null, 999]]);
  assert.deepEqual(await get('55'), [[105, 2]]);

  // Nur ein Konto (auch mit mehreren Meldungen): nirgends etwas
  await setup([[0, '55', 100]]);
  await asSuper();
  await db.query(`insert into public.community_prices (user_id, product_id, chain, region, price_cents, observed_on) values ($1, 'milch-1', 'rewe', '55', 120, current_date - 1)`, [u[0]]);
  await as(u[1]);
  for (const r of ['55', '80', null]) assert.deepEqual(await get(r), []);
  await asAnon();
  await fails(`select * from public.community_prices('55')`, [], /permission denied/, 'anon');

  await asSuper();
  await db.query(`delete from public.community_prices`);
  await db.query(`delete from auth.users where email like 'region%'`);
});

await test('Löschfristen: nur Abgelaufenes weg, niemand ruft sie von außen auf', async () => {
  await asSuper();
  const [a] = (await q(`select id from auth.users order by created_at limit 1`)).map((r) => r.id);
  const uu = '00000000-0000-4000-8000-0000000000';
  await db.query(`insert into public.app_events (at, install_id, session_id, user_id, name) values
    (now() - interval '181 days', '${uu}01', '${uu}01', $1, 'alt_event'), (now() - interval '10 days', '${uu}01', '${uu}01', $1, 'neu_event')`, [a]);
  await db.query(`insert into public.purchases (id, owner_user, bought_on, chain, total_cents, source, deleted_at) values
    ('${uu}11', $1, current_date, 'rewe', 100, 'bon', now() - interval '91 days'),
    ('${uu}12', $1, current_date, 'rewe', 100, 'bon', now() - interval '5 days'),
    ('${uu}13', $1, date '2021-01-01', 'rewe', 100, 'bon', null)`, [a]);
  await db.query(`insert into public.community_prices (user_id, product_id, chain, price_cents, observed_on) values
    ($1, 'alt', 'lidl', 100, current_date - 91), ($1, 'neu', 'lidl', 100, current_date - 5)`, [a]);
  await db.query(`insert into public.offer_melder_runs (kind, user_id, at) values ('search', $1, now() - interval '31 days'), ('search', $1, now() - interval '29 days')`, [a]);
  const runs = (await one(`select count(*)::int as n from public.offer_melder_runs`)).n;
  await db.query(`insert into private.invite_attempts (user_id, attempted_at) values ($1, now() - interval '2 days')`, [a]);
  await ingest([await obs(1, 100, 2), await obs(2, 200, 2, { chain: 'rewe' })]);
  await db.query(`update open_data.current_prices set last_seen = current_date - 181 where price_cents = 200`);
  await db.query(`update open_data.price_history set changed_on = current_date - 731 where price_cents = 200`);
  await db.query(`insert into open_data.products (ean, name) values ('99999999', 'ohne Preis')`);
  await db.query(`insert into public.open_price_runs (at) values (now() - interval '91 days'), (now() - interval '89 days')`);
  await db.query(`insert into public.chain_offer_runs (at) values (now() - interval '91 days'), (now() - interval '89 days')`);
  await db.query(`insert into public.chain_offers (id, retailer, name, fetched_at) values ('neu', 'aldi_sued', 'X', now() - interval '23 hours'), ('alt', 'aldi_sued', 'X', now() - interval '25 hours')`);
  const version = (await currentPrices(a)).v;
  const r = (await one(`select private.cleanup_old_data() as r`)).r;
  assert.deepEqual([r.price_history, r.current_prices, r.price_products, r.open_prices, r.open_price_runs, r.chain_offer_runs, r.chain_offers], [1, 1, 1, 0, 1, 1, 1]);
  const left = await currentPrices(a, version);
  assert.deepEqual(left.p.map((p) => p[4].map((x) => x[1])), [[100]], 'neue Version ohne den abgelaufenen Preis');
  await cleanPrices();
  await db.exec(`delete from public.open_price_runs; delete from public.chain_offer_runs; delete from public.chain_offers;`);
  assert.equal(r.offer_melder_runs, 1);
  assert.equal((await one(`select count(*)::int as n from public.offer_melder_runs`)).n, runs - 1);
  assert.equal(r.invite_attempts, 1);
  assert.equal(r.app_events, 1);
  assert.equal(r.purchases, 1);
  assert.equal(r.community_prices, 1);
  assert.deepEqual((await q(`select id from public.purchases where id::text like '${uu}%' order by id`)).map((x) => x.id), [`${uu}12`, `${uu}13`], 'alte, nicht gelöschte Belege bleiben');
  await as(a);
  await fails(`select private.cleanup_old_data()`, [], /permission denied/, 'Konto räumt auf');
  await asAnon();
  await fails(`select private.cleanup_old_data()`, [], /permission denied/, 'anon räumt auf');
});

await test('Datenauszug: eigene Daten vollständig, fremde nie, nur angemeldet', async () => {
  await asSuper();
  const uu = '00000000-0000-4000-8000-0000000000';
  const [a, b] = (await q(`select id from auth.users order by created_at limit 2`)).map((r) => r.id);
  await db.query(`insert into public.purchases (id, owner_user, bought_on, chain, total_cents, source) values ('${uu}21', $1, current_date, 'lidl', 777, 'bon')`, [b]);
  await as(a);
  const x = (await one(`select public.my_data_export() as x`)).x;
  assert.ok(x.konto.email.includes('@'));
  assert.equal(x.profil.id, a);
  assert.ok(x.ausgaben.some((p) => p.id === `${uu}13`));
  assert.ok(!x.ausgaben.some((p) => p.id === `${uu}12`), 'Gelöschtes nicht');
  assert.ok(x.geteilte_preise.some((p) => p.product_id === 'neu'));
  assert.ok(x.nutzungsdaten.some((e) => e.name === 'neu_event'));
  assert.ok(!JSON.stringify(x).includes(`${uu}21`), 'persönliche Ausgabe eines anderen Kontos');
  assert.ok(x.ausgaben.every((p) => p.owner_user === a || x.gruppen.some((g) => g.id === p.household_id)));
  await asAnon();
  await fails(`select public.my_data_export()`, [], /permission denied/, 'anon');
  await asSuper();
  await db.query(`delete from public.purchases where id::text like '${uu}%'`);
  await db.query(`delete from public.app_events where name = 'neu_event'`);
  await db.query(`delete from public.community_prices where product_id = 'neu'`);
});

console.log(`\n✅ rls.test: ${passed} Tests grün`);

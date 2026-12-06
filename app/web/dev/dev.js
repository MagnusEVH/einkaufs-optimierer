// Entwickler-Dashboard: liest die Auswertungen aus Supabase (nur Admins)
// und zeichnet Kacheln, Tagesverlauf, Trichter, Sankey der Nutzerpfade und
// Ereignislisten. Ohne Bibliotheken: Anmeldung und Abfragen per fetch.
'use strict';

(function () {
  // ── Namen für Menschen ─────────────────────────────────────────────────
  const SCREENS = {
    start: 'Start', liste: 'Liste', karte: 'Karte', apps: 'Meine Apps', angebote: 'Angebote', ausgaben: 'Ausgaben', profil: 'Profil',
    plan: 'Plan', einkauf: 'Einkauf', einkauf_abschluss: 'Abschluss', haushalt: 'Haushalt',
    konto_anmelden: 'Anmelden', konto_registrieren: 'Registrieren', konto_code: 'Code eingeben',
    konto_vergessen: 'Passwort vergessen', konto_neues_passwort: 'Neues Passwort',
    konto_passwort_aendern: 'Passwort ändern', konto_link_ungueltig: 'Link ungültig', Ende: 'Ende',
  };
  const EVENTS = {
    app_start: 'App gestartet', screen_view: 'Bildschirm', start_register_tap: '„Konto anlegen“ getippt',
    start_signin_tap: '„Ich habe ein Konto“ getippt', start_guest_tap: 'Ohne Konto weiter', start_done: 'Start verlassen',
    signup_submitted: 'Registrierung abgeschickt', signup_ok: 'Code verschickt', signup_failed: 'Registrierung gescheitert',
    signup_verify_ok: 'E-Mail bestätigt', signup_verify_failed: 'Code falsch', first_account_confirmed: 'Erstes Konto bestätigt',
    signin_submitted: 'Anmeldung abgeschickt', signin_ok: 'Angemeldet', signin_failed: 'Anmeldung gescheitert',
    reset_request_ok: 'Reset-Code verschickt', reset_request_failed: 'Reset-Code gescheitert', reset_ok: 'Passwort neu gesetzt',
    reset_failed: 'Passwort setzen gescheitert', code_resent: 'Code erneut geschickt',
    item_added: 'Artikel hinzugefügt', first_item_added: 'Erster Artikel', variant_chosen: 'Sorte gewählt', list_pasted: 'Liste eingefügt', commute_planned: 'Arbeitsroute geplant', amount_set: 'Menge gesetzt',
    plan_shown: 'Plan angezeigt', trip_started: 'Einkauf gestartet', first_trip_started: 'Erster Einkauf gestartet',
    trip_finished: 'Einkauf abgeschlossen', first_trip_finished: 'Erster Einkauf abgeschlossen', trip_cancelled: 'Einkauf abgebrochen',
  };
  const FUNNELS = [
    {
      id: 'register', name: 'Erstregistrierung',
      hint: 'Vom Startbildschirm bis zum ersten Artikel. Gezählt werden Geräte, die die Schritte in dieser Reihenfolge erreichen.',
      steps: ['screen_view:start', 'start_register_tap', 'screen_view:konto_registrieren', 'signup_submitted', 'signup_ok', 'signup_verify_ok', 'first_item_added'],
    },
    {
      id: 'activation', name: 'Aktivierung (alle Geräte)',
      hint: 'Vom App-Start bis zum ersten abgeschlossenen Einkauf, mit oder ohne Konto.',
      steps: ['app_start', 'first_item_added', 'plan_shown', 'first_trip_started', 'first_trip_finished'],
    },
    {
      id: 'trip', name: 'Einkauf',
      hint: 'Vom Plan bis zum Abschluss. Wie viele planen, starten und beenden wirklich?',
      steps: ['plan_shown', 'trip_started', 'trip_finished'],
    },
    {
      id: 'reset', name: 'Passwort vergessen',
      hint: 'Kommen Leute nach „Passwort vergessen“ wieder hinein?',
      steps: ['screen_view:konto_vergessen', 'reset_request_ok', 'reset_ok'],
    },
  ];
  const stepLabel = (s) => {
    const [name, screen] = s.split(':');
    if (screen) return (name === 'screen_view' ? '' : (EVENTS[name] || name) + ' · ') + (SCREENS[screen] || screen) + (name === 'screen_view' ? ' gesehen' : '');
    return EVENTS[name] || name;
  };
  const screenLabel = (node) => {
    const m = /^(\d+)\. (.*)$/.exec(node);
    return m ? SCREENS[m[2]] || m[2] : node;
  };

  const fmt = new Intl.NumberFormat('de-DE');
  const pct = (a, b) => (b > 0 ? Math.round((a / b) * 1000) / 10 : 0).toLocaleString('de-DE') + ' %';
  const dur = (s) => (s == null ? '' : s < 90 ? `${Math.round(s)} s` : s < 5400 ? `${Math.round(s / 60)} min` : `${Math.round(s / 3600)} h`);
  const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
  const $ = (id) => document.getElementById(id);

  // ── Server ─────────────────────────────────────────────────────────────
  const stored = JSON.parse(localStorage.getItem('dev_server') || '{}');
  const cfg = {
    url: (window.DEV_CONFIG && !window.DEV_CONFIG.url.startsWith('__') ? window.DEV_CONFIG.url : stored.url || '').replace(/\/$/, ''),
    key: window.DEV_CONFIG && !window.DEV_CONFIG.key.startsWith('__') ? window.DEV_CONFIG.key : stored.key || '',
  };
  let session = JSON.parse(sessionStorage.getItem('dev_session') || 'null');

  async function auth(body, grant) {
    const r = await fetch(`${cfg.url}/auth/v1/token?grant_type=${grant}`, {
      method: 'POST',
      headers: { apikey: cfg.key, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(j.msg || j.error_description || j.message || `Fehler ${r.status}`);
    session = { access: j.access_token, refresh: j.refresh_token, exp: Date.now() + (j.expires_in - 60) * 1000 };
    sessionStorage.setItem('dev_session', JSON.stringify(session));
  }

  async function rpc(name, params = {}, retry = true) {
    if (session && Date.now() > session.exp) await auth({ refresh_token: session.refresh }, 'refresh_token');
    const r = await fetch(`${cfg.url}/rest/v1/rpc/${name}`, {
      method: 'POST',
      headers: { apikey: cfg.key, Authorization: `Bearer ${session.access}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(params),
    });
    if (r.status === 401 && retry) {
      await auth({ refresh_token: session.refresh }, 'refresh_token');
      return rpc(name, params, false);
    }
    const j = await r.json().catch(() => null);
    if (!r.ok) {
      const msg = j?.message || `Fehler ${r.status}`;
      throw new Error(msg.includes('admins only') ? 'Dieses Konto ist nicht als Admin eingetragen.' : msg);
    }
    return j;
  }

  // ── Anmeldung ──────────────────────────────────────────────────────────
  function showLogin(message) {
    $('app').hidden = true;
    $('login').hidden = false;
    $('login-error').textContent = message || '';
    const form = $('login-form');
    form.url.value = cfg.url;
    form.key.value = cfg.key;
    $('config-box').open = !cfg.url || !cfg.key;
  }

  $('login-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const f = e.target;
    cfg.url = (f.url.value || cfg.url).trim().replace(/\/$/, '');
    cfg.key = (f.key.value || cfg.key).trim();
    localStorage.setItem('dev_server', JSON.stringify({ url: cfg.url, key: cfg.key }));
    $('login-error').textContent = '';
    try {
      await auth({ email: f.email.value.trim().toLowerCase(), password: f.password.value }, 'password');
      f.password.value = '';
      start();
    } catch (err) {
      $('login-error').textContent = err.message.includes('Invalid login') ? 'E-Mail oder Passwort stimmt nicht.' : err.message;
    }
  });

  $('logout').addEventListener('click', () => {
    session = null;
    sessionStorage.removeItem('dev_session');
    showLogin();
  });

  // ── Laden ──────────────────────────────────────────────────────────────
  const days = () => Number($('days').value);
  const since = () => new Date(Date.now() - days() * 86400000).toISOString();

  async function start() {
    $('login').hidden = true;
    $('app').hidden = false;
    await loadAll();
  }

  async function loadAll() {
    $('error').hidden = true;
    try {
      const [overview, paths] = await Promise.all([
        rpc('admin_overview', { p_days: days() }),
        rpc('admin_paths', { p_since: since(), p_max_steps: Number($('path-steps').value) }),
      ]);
      renderTiles(overview);
      renderUsage(overview.by_day || []);
      renderTop(overview.top_events || []);
      renderPlatforms(overview.platforms || []);
      renderFilter(overview.top_events || []);
      lastPaths = paths;
      renderSankey(paths);
      await Promise.all([runFunnel(), loadRecent()]);
      $('stand').textContent = `Stand ${new Date().toLocaleString('de-DE')} · letzte ${days()} Tage`;
    } catch (err) {
      if (/JWT|token|refresh/i.test(err.message)) return showLogin('Bitte neu anmelden.');
      $('error').textContent = err.message;
      $('error').hidden = false;
    }
  }

  $('reload').addEventListener('click', loadAll);
  $('days').addEventListener('change', loadAll);
  $('path-steps').addEventListener('change', loadAll);
  $('path-min').addEventListener('change', () => renderSankey(lastPaths));
  window.addEventListener('resize', () => lastPaths && renderSankey(lastPaths));

  // ── Kacheln ────────────────────────────────────────────────────────────
  function renderTiles(o) {
    const mb = (b) => `${fmt.format(Math.round(b / 1048576))} MB`;
    const tiles = [
      ['Konten', o.accounts, `${fmt.format(o.active_7d)} aktiv in 7 Tagen`],
      ['Haushalte', o.households, `${fmt.format(o.shared_households)} geteilt`],
      ['Geräte heute', o.devices_1d, `${fmt.format(o.users_1d)} angemeldet`],
      ['Geräte 7 Tage', o.devices_7d, `${fmt.format(o.users_7d)} angemeldet`],
      ['Geräte 30 Tage', o.devices_30d, ''],
      ['Sitzungen 7 Tage', o.sessions_7d, o.devices_7d ? `${(o.sessions_7d / o.devices_7d).toLocaleString('de-DE', { maximumFractionDigits: 1 })} pro Gerät` : ''],
      ['Offene Artikel', o.items_open, 'auf allen Listen'],
      ['Ereignisse 24 h', o.events_24h, `${fmt.format(o.events_total)} gespeichert · DB ${mb(o.db_bytes)}`],
    ];
    $('tiles').innerHTML = tiles
      .map(([l, v, s]) => `<div class="tile"><div class="label">${esc(l)}</div><div class="value">${fmt.format(v ?? 0)}</div><div class="sub">${esc(s)}</div></div>`)
      .join('');
  }

  // ── Tagesverlauf (eine Reihe: Geräte) ──────────────────────────────────
  function renderUsage(rows) {
    const el = $('usage');
    if (!rows.length) return (el.innerHTML = '<div class="empty">Noch keine Daten im Zeitraum.</div>');
    // Lücken füllen: jeder Tag eine Säule
    const map = new Map(rows.map((r) => [r.day, r]));
    const list = [];
    for (let i = days() - 1; i >= 0; i--) {
      const d = new Date(Date.now() - i * 86400000).toISOString().slice(0, 10);
      list.push(map.get(d) || { day: d, devices: 0, sessions: 0, events: 0 });
    }
    const W = 1000, H = 220, L = 36, B = 24, T = 8;
    const max = Math.max(1, ...list.map((r) => r.devices));
    const nice = niceMax(max);
    const bw = (W - L) / list.length;
    const y = (v) => T + (H - T - B) * (1 - v / nice);
    let s = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Aktive Geräte pro Tag">`;
    for (const t of ticks(nice)) s += `<g class="grid"><line x1="${L}" x2="${W}" y1="${y(t)}" y2="${y(t)}"/></g><text x="${L - 6}" y="${y(t) + 4}" text-anchor="end">${fmt.format(t)}</text>`;
    list.forEach((r, i) => {
      const x = L + i * bw, h = H - B - y(r.devices), w = Math.max(1, bw - 2);
      if (r.devices > 0) s += `<path class="bar" d="${roundTop(x + 1, y(r.devices), w, h, Math.min(4, w / 2))}"/>`;
      s += `<rect class="hit" x="${x}" y="${T}" width="${bw}" height="${H - T - B}" data-i="${i}"/>`;
      if (i % Math.ceil(list.length / 10) === 0) s += `<text x="${x + bw / 2}" y="${H - 6}" text-anchor="middle">${r.day.slice(8, 10)}.${r.day.slice(5, 7)}.</text>`;
    });
    s += `<line x1="${L}" x2="${W}" y1="${H - B}" y2="${H - B}" stroke="var(--ink-subtle)"/></svg>`;
    el.innerHTML = s;
    el.querySelectorAll('.hit').forEach((h) =>
      hover(h, () => {
        const r = list[h.dataset.i];
        return `${new Date(r.day).toLocaleDateString('de-DE', { weekday: 'short', day: '2-digit', month: '2-digit' })}<br>` +
          `<b>${fmt.format(r.devices)}</b> Geräte · ${fmt.format(r.sessions)} Sitzungen · ${fmt.format(r.events)} Ereignisse`;
      }),
    );
  }
  const niceMax = (v) => { const p = 10 ** Math.floor(Math.log10(v)); return Math.ceil(v / p) * p; };
  const ticks = (m) => [0, m / 2, m].map((t) => Math.round(t));
  const roundTop = (x, y, w, h, r) => `M${x},${y + h}V${y + r}Q${x},${y} ${x + r},${y}H${x + w - r}Q${x + w},${y} ${x + w},${y + r}V${y + h}Z`;

  // ── Trichter ───────────────────────────────────────────────────────────
  const presetSel = $('funnel-preset');
  presetSel.innerHTML = FUNNELS.map((f) => `<option value="${f.id}">${esc(f.name)}</option>`).join('') + '<option value="custom">Eigene Schritte</option>';
  const setPreset = () => {
    const f = FUNNELS.find((x) => x.id === presetSel.value);
    if (f) $('funnel-steps').value = f.steps.join('\n');
    $('funnel-hint').textContent = f ? f.hint : 'Eigene Schritte unten.';
  };
  presetSel.addEventListener('change', () => { setPreset(); runFunnel(); });
  $('funnel-run').addEventListener('click', () => { presetSel.value = 'custom'; $('funnel-hint').textContent = 'Eigene Schritte.'; runFunnel(); });
  setPreset();

  async function runFunnel() {
    const steps = $('funnel-steps').value.split('\n').map((s) => s.trim()).filter(Boolean).slice(0, 12);
    if (!steps.length) return;
    const rows = await rpc('admin_funnel', { p_steps: steps, p_since: since() });
    const first = Number(rows[0]?.devices || 0);
    const el = $('funnel');
    if (!first) return (el.innerHTML = '<div class="empty">Im Zeitraum hat noch kein Gerät den ersten Schritt erreicht.</div>');
    el.innerHTML = rows.map((r, i) => {
      const n = Number(r.devices), prev = i ? Number(rows[i - 1].devices) : n, w = (n / first) * 100;
      const drop = prev - n;
      return `<div class="f-row" data-i="${i}">
        <div class="f-name">${esc(stepLabel(r.name))}<small>${esc(r.name)}</small></div>
        <div class="f-track" aria-label="${fmt.format(n)} Geräte, ${pct(n, first)}">
          <div class="f-fill ${w >= 99.9 ? 'full' : ''}" style="width:${w}%"></div>
          <span class="f-label ${w < 14 ? 'out' : ''}" style="${w < 14 ? `left:calc(${w}% + 8px)` : ''}">${fmt.format(n)}</span>
        </div>
        <div class="f-stats">${pct(n, first)} vom Start${i ? `<br><span class="${drop > 0 ? 'f-drop' : ''}">−${fmt.format(drop)} (${pct(drop, prev)})</span>${r.median_seconds != null ? ` · ⌀ ${dur(Number(r.median_seconds))}` : ''}` : ''}</div>
      </div>`;
    }).join('');
    el.querySelectorAll('.f-row').forEach((row) =>
      hover(row.querySelector('.f-track'), () => {
        const i = Number(row.dataset.i), r = rows[i], n = Number(r.devices);
        const prev = i ? Number(rows[i - 1].devices) : n;
        return `<b>${esc(stepLabel(r.name))}</b><br>${fmt.format(n)} Geräte · ${pct(n, first)} vom Start` +
          (i ? `<br>vom Schritt davor: ${pct(n, prev)} weiter, ${fmt.format(prev - n)} abgebrochen` : '') +
          (r.median_seconds != null ? `<br>Median-Dauer seit Schritt davor: ${dur(Number(r.median_seconds))}` : '');
      }),
    );
  }

  // ── Sankey ─────────────────────────────────────────────────────────────
  let lastPaths = null;
  function renderSankey(rows) {
    const el = $('sankey');
    const min = Number($('path-min').value);
    const links = rows.map((r) => ({ s: r.source, t: r.target, v: Number(r.sessions) })).filter((l) => l.v >= min);
    if (!links.length) {
      $('paths-table').innerHTML = '';
      return (el.innerHTML = `<div class="empty">Noch keine Pfade mit mindestens ${min} Sitzung(en) im Zeitraum.</div>`);
    }
    // Knoten mit Spalte (Schritt) und Wert
    const nodes = new Map();
    const node = (id) => {
      if (!nodes.has(id)) nodes.set(id, { id, col: Number(id.split('.')[0]) - 1, in: 0, out: 0, end: id.endsWith('. Ende') });
      return nodes.get(id);
    };
    for (const l of links) { node(l.s).out += l.v; node(l.t).in += l.v; }
    for (const n of nodes.values()) n.v = Math.max(n.in, n.out);
    const cols = Math.max(...[...nodes.values()].map((n) => n.col)) + 1;
    const W = Math.max(el.clientWidth || 900, cols * 150), nodeW = 10, gap = 14, labelW = 130;
    const byCol = Array.from({ length: cols }, () => []);
    for (const n of nodes.values()) byCol[n.col].push(n);
    for (const c of byCol) c.sort((a, b) => (a.end - b.end) || b.v - a.v);
    const colTotals = byCol.map((c) => c.reduce((a, n) => a + n.v, 0));
    const tallest = Math.max(...byCol.map((c, i) => colTotals[i] + 0 * c.length));
    const maxNodes = Math.max(...byCol.map((c) => c.length));
    const H = Math.max(260, Math.min(720, 60 + maxNodes * 46));
    const k = (H - gap * (maxNodes - 1)) / tallest;
    const x = (col) => (cols === 1 ? 0 : (col * (W - nodeW - labelW)) / (cols - 1));
    byCol.forEach((c) => {
      let y = 0;
      for (const n of c) { n.x = x(n.col); n.y = y; n.h = Math.max(2, n.v * k); y += n.h + gap; }
    });
    // Bänder: Abgänge nach Ziel-Höhe, Zugänge nach Quell-Höhe sortiert
    for (const n of nodes.values()) { n.so = 0; n.to = 0; }
    const sorted = [...links].sort((a, b) => nodes.get(a.s).y - nodes.get(b.s).y || nodes.get(a.t).y - nodes.get(b.t).y);
    for (const l of [...links].sort((a, b) => nodes.get(a.t).y - nodes.get(b.t).y)) {
      const s = nodes.get(l.s); l.sy = s.y + s.so; s.so += l.v * k;
    }
    for (const l of sorted) {
      const t = nodes.get(l.t); l.ty = t.y + t.to; t.to += l.v * k;
    }
    let svg = `<svg viewBox="-2 -4 ${W + 4} ${H + 8}" role="img" aria-label="Nutzerpfade als Sankey-Diagramm">`;
    links.forEach((l, i) => {
      const s = nodes.get(l.s), t = nodes.get(l.t), h = Math.max(1, l.v * k);
      const x0 = s.x + nodeW, x1 = t.x, xm = (x0 + x1) / 2;
      svg += `<path class="s-link ${t.end ? 'end' : ''}" data-i="${i}" d="M${x0},${l.sy}C${xm},${l.sy} ${xm},${l.ty} ${x1},${l.ty}L${x1},${l.ty + h}C${xm},${l.ty + h} ${xm},${l.sy + h} ${x0},${l.sy + h}Z"/>`;
    });
    for (const n of nodes.values()) {
      svg += `<rect class="s-node ${n.end ? 'end' : ''}" x="${n.x}" y="${n.y}" width="${nodeW}" height="${n.h}" rx="2" data-id="${esc(n.id)}"/>`;
      svg += `<text class="s-label" x="${n.x + nodeW + 6}" y="${n.y + n.h / 2 + 4}">${esc(screenLabel(n.id))} <tspan class="n">${fmt.format(n.v)}</tspan></text>`;
    }
    svg += '</svg>';
    el.innerHTML = svg;
    el.querySelectorAll('.s-link').forEach((p) =>
      hover(p, () => {
        const l = links[p.dataset.i], s = nodes.get(l.s);
        return `<b>${esc(screenLabel(l.s))}</b> → <b>${esc(screenLabel(l.t))}</b><br>${fmt.format(l.v)} Sitzungen · ${pct(l.v, s.out || s.v)} von ${esc(screenLabel(l.s))}`;
      }),
    );
    el.querySelectorAll('.s-node').forEach((r) =>
      hover(r, () => {
        const n = nodes.get(r.dataset.id);
        const ends = links.filter((l) => l.s === n.id && nodes.get(l.t).end).reduce((a, l) => a + l.v, 0);
        return `<b>Schritt ${n.col + 1}: ${esc(screenLabel(n.id))}</b><br>${fmt.format(n.v)} Sitzungen` +
          (n.out ? `<br>danach Ende: ${fmt.format(ends)} (${pct(ends, n.out)})` : '');
      }),
    );
    // Tabelle (gleiche Daten, für genaue Werte)
    $('paths-table').innerHTML = `<table><thead><tr><th>Von</th><th>Nach</th><th class="r">Sitzungen</th><th class="r">Anteil</th></tr></thead><tbody>${
      [...links].sort((a, b) => a.s.localeCompare(b.s, 'de', { numeric: true }) || b.v - a.v).map((l) =>
        `<tr><td>${esc(l.s.split('.')[0])}. ${esc(screenLabel(l.s))}</td><td>${esc(screenLabel(l.t))}</td><td class="r">${fmt.format(l.v)}</td><td class="r">${pct(l.v, nodes.get(l.s).out)}</td></tr>`).join('')
    }</tbody></table>`;
  }

  // ── Listen ─────────────────────────────────────────────────────────────
  function renderTop(rows) {
    if (!rows.length) return ($('top-events').innerHTML = '<div class="empty">Noch keine Ereignisse.</div>');
    const max = rows[0].count;
    $('top-events').innerHTML = `<table><tbody>${rows.map((r) =>
      `<tr><td>${esc(EVENTS[r.name] || r.name)}<br><small class="muted">${esc(r.name)}</small></td><td class="r"><span class="mini-bar" style="width:${Math.max(2, (r.count / max) * 80)}px"></span>${fmt.format(r.count)}</td></tr>`).join('')}</tbody></table>`;
  }
  function renderPlatforms(rows) {
    if (!rows.length) return ($('platforms').innerHTML = '<div class="empty">Noch keine Geräte.</div>');
    const total = rows.reduce((a, r) => a + r.devices, 0);
    $('platforms').innerHTML = `<table><thead><tr><th>Plattform</th><th class="r">Geräte</th><th class="r">Anteil</th></tr></thead><tbody>${rows.map((r) =>
      `<tr><td>${esc(r.platform)}</td><td class="r">${fmt.format(r.devices)}</td><td class="r">${pct(r.devices, total)}</td></tr>`).join('')}</tbody></table>`;
  }
  function renderFilter(rows) {
    const sel = $('recent-filter'), cur = sel.value;
    sel.innerHTML = '<option value="">alle</option>' + rows.map((r) => `<option value="${esc(r.name)}">${esc(EVENTS[r.name] || r.name)}</option>`).join('');
    sel.value = cur;
  }
  $('recent-filter').addEventListener('change', loadRecent);
  async function loadRecent() {
    const name = $('recent-filter').value || null;
    const rows = await rpc('admin_recent_events', { p_limit: 300, p_name: name });
    $('recent').innerHTML = rows.length ? `<table><thead><tr><th>Zeit</th><th>Ereignis</th><th>Bildschirm</th><th>Details</th><th>Gerät</th><th>Plattform</th></tr></thead><tbody>${rows.map((r) =>
      `<tr><td class="num">${new Date(r.at).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' })}</td>
       <td>${esc(EVENTS[r.name] || r.name)}</td><td>${esc(SCREENS[r.screen] || r.screen || '')}</td>
       <td><small>${esc(Object.entries(r.props || {}).map(([k, v]) => `${k}=${v}`).join(', '))}</small></td>
       <td class="num">${esc(r.device)}${r.signed_in ? ' 👤' : ''}</td><td>${esc(r.platform || '')} <small class="muted">${esc(r.app_version || '')}</small></td></tr>`).join('')}</tbody></table>`
      : '<div class="empty">Keine Ereignisse.</div>';
  }

  // ── Tooltip ────────────────────────────────────────────────────────────
  const tip = $('tip');
  function hover(el, html) {
    el.addEventListener('mousemove', (e) => {
      tip.innerHTML = html();
      tip.hidden = false;
      const r = tip.getBoundingClientRect();
      tip.style.left = `${Math.min(e.clientX + 14, innerWidth - r.width - 8)}px`;
      tip.style.top = `${Math.max(8, e.clientY - r.height - 12)}px`;
      el.classList.add('hot');
    });
    el.addEventListener('mouseleave', () => { tip.hidden = true; el.classList.remove('hot'); });
  }

  // ── Start ──────────────────────────────────────────────────────────────
  if (session && cfg.url && cfg.key) start(); else showLogin();
})();

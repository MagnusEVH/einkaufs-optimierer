/*
 * Kassenbon-Leser für den Einkaufs-Optimierer.
 *
 * Wandelt den Text eines Kassenbons (aus der Texterkennung oder eingefügt)
 * in Artikelzeilen mit Preis um. Reine Funktion ohne Seiteneffekte, damit sie
 * im Browser (bon.html) und in Node-Tests (backend_tests) gleich läuft.
 */
(function (root) {
  'use strict';

  var CHAINS = [
    [/\brewe\b/i, 'rewe'],
    [/\blidl\b/i, 'lidl'],
    [/aldi\s*s(ü|u|ue)d/i, 'aldi_sued'],
    [/aldi\s*nord/i, 'aldi_nord'],
    [/\baldi\b/i, 'aldi_sued'],
    [/netto\s*marken|netto-online|\bnetto\b(?!\s*(brutto|betrag|\d))/i, 'netto'],
    [/\bdm\b|dm-drogerie|drogerie\s*markt/i, 'dm'],
    [/rossmann/i, 'rossmann'],
    // Ohne Preise im Katalog, aber fürs Ausgabenbuch
    [/\bedeka\b|\bmarktkauf\b/i, 'edeka'],
    [/kaufland/i, 'kaufland'],
    [/\bpenny\b/i, 'penny'],
    [/\bnorma\b/i, 'norma'],
    [/\bglobus\b/i, 'globus'],
    [/\bm(ü|u|ue)ller\b/i, 'mueller']
  ];

  // Tankstellen (Marke -> Anzeigename). ambiguous = nur mit Tankstellen-Kontext
  var FUEL_BRANDS = [
    [/\baral\b/i, 'Aral'],
    [/\bshell\b/i, 'Shell'],
    [/\besso\b/i, 'Esso'],
    [/\bJET\b|\bjet\s+tank/i, 'JET', true],
    [/total\s*energies\b|^\s*total(?:\s+(?:tank|station|service)\w*)?\s*$/im, 'TotalEnergies'],
    [/\bavia\b/i, 'Avia'],
    [/\borlen\b|\bstar\s+(?:tank|station)\w*|^\s*star\s*$/im, 'Star', true],
    [/\bhem\b/i, 'HEM', true],
    [/\bomv\b/i, 'OMV'],
    [/\bbft\b/i, 'bft'],
    [/\bagip\b|\beni\b/i, 'Agip'],
    [/\bwestfalen\b/i, 'Westfalen', true],
    [/\braiffeisen\b/i, 'Raiffeisen', true],
    [/\bq1\b/i, 'Q1', true],
    [/\bhoyer\b/i, 'Hoyer', true],
    [/\bclassic\b/i, 'Classic', true],
    [/\btamoil\b/i, 'Tamoil'],
    [/\bcalpam\b/i, 'Calpam'],
    [/\bsprint\b/i, 'Sprint', true]
  ];
  var FUEL_PRODUCT_RE = /\b(super\s*e\s*(10|5)|super\s*plus|superplus|super\s*95|diesel|v-?\s*power|ultimate|ad\s*blue|lpg|autogas|e10|e5)\b/i;
  var FUEL_CONTEXT_RE = /tank|zapf|s(ä|a|ae)ule|kraftstoff|\bpumpe\b/i;

  // Ende der Artikelliste
  var STOP_RE = /^(summe|zu zahlen|total|gesamt(betrag)?|zwischensumme|betrag|endsumme)\b/i;
  // Zeilen ohne Artikel
  var SKIP_RE = /(pfand|leergut|mwst|ust\b|steuer|netto\s+brutto|brutto|rückgeld|rueckgeld|gegeben|kartenzahlung|ec-?karte|girocard|visa|mastercard|payback|bonus|coupon|punkte|kundenkarte|lidl plus|^bar\b|geg(\.|eben)?\s*bar\b|^eur\b|^kasse|^bon\b|^beleg|^datum|^uhrzeit|^filiale|^tel|^ust-?id|^st\.?-?nr|zapfs|s(ä|a|ae)ule\b|pumpe\b|bon-?\s?nr|ta-?\s?nr|terminal|steuer-?nr|ust-?id|\bnetto\b)/i;
  // Pfand und Leergut: kein Artikel, zählt aber zum Endpreis (Ausgabenbuch)
  var PFAND_RE = /pfand/i;
  // Rabattzeile, auch wenn die Texterkennung das Minus verschluckt hat
  // ("Preisvorteil 0,50"). Nur wenn außer dem Rabattwort kaum Text da ist,
  // damit "Aktion Kaffee 500g 4,99" ein Artikel bleibt.
  var DISCOUNT_WORD_RE = /[a-zäöüß]*(rabatt|preisvorteil|nachlass|aktion|ersparnis|vorteil)[a-zäöüß]*/gi;
  function isDiscountTitle(title) {
    DISCOUNT_WORD_RE.lastIndex = 0;
    if (!DISCOUNT_WORD_RE.test(title)) return false;
    return letters(title.replace(DISCOUNT_WORD_RE, '')) < 3;
  }
  var LEERGUT_RE = /leergut|pfandr(ü|u|ue)ckgabe|pfandbon/i;

  // OCR verwechselt in Preisen gern Buchstaben mit Ziffern: "l,99", "O,99"
  function fixDigits(s) {
    return s.replace(/(^|[\s-])([0-9lIO|]{1,3})[.,]([0-9lIO|]{2,3})(?=\s|$|[A-Z*])/g, function (m, pre, a, b) {
      if (!/[0-9]/.test(a + b) || (b.length === 3 && !/[lIO|]/.test(a + b))) return m;
      var f = function (x) { return x.replace(/[lI|]/g, '1').replace(/O/g, '0'); };
      return pre + f(a) + ',' + f(b);
    });
  }

  function cents(str) {
    // Ab 1.000 € mit Tausenderpunkt: "1.200,50"
    var m = /(-?)(\d{1,3}(?:\.\d{3})+(?=,)|\d{1,4})[.,](\d{2})/.exec(str);
    if (!m) return null;
    var v = parseInt(m[2].replace(/\./g, ''), 10) * 100 + parseInt(m[3], 10);
    return m[1] ? -v : v;
  }

  function letters(s) {
    var m = s.match(/[a-zäöüß]/gi);
    return m ? m.length : 0;
  }

  function detectChain(text) {
    var head = text.split('\n').slice(0, 12).join('\n');
    for (var i = 0; i < CHAINS.length; i++) if (CHAINS[i][0].test(head)) return CHAINS[i][1];
    for (var k = 0; k < CHAINS.length; k++) if (CHAINS[k][0].test(text)) return CHAINS[k][1];
    return null;
  }

  function pad(n) { return (n < 10 ? '0' : '') + n; }

  function detectDate(text) {
    var re = /(\d{1,2})\.(\d{1,2})\.(\d{4}|\d{2})(?!\d)/g;
    var m;
    while ((m = re.exec(text)) !== null) {
      var d = parseInt(m[1], 10);
      var mo = parseInt(m[2], 10);
      var y = parseInt(m[3], 10);
      if (y < 100) y += 2000;
      if (d >= 1 && d <= 31 && mo >= 1 && mo <= 12 && y >= 2020 && y <= 2100) return y + '-' + pad(mo) + '-' + pad(d);
    }
    return null;
  }

  // "2 Stk x 0,99" / "2 x 0,99" / "0,99 x 2"
  var QTY_RE = /(?:^|\s)(\d{1,3})\s*(?:stk\.?|st\.?|stück)?\s*[x×*]\s*(-?(?:\d{1,3}(?:\.\d{3})+,\d{2}|\d{1,4}[.,]\d{2}))/i;
  var QTY_RE2 = /(-?(?:\d{1,3}(?:\.\d{3})+,\d{2}|\d{1,4}[.,]\d{2}))\s*[x×*]\s*(\d{1,3})(?:\s|$)/i;
  // Gewicht/Volumen mit Einzelpreis: "0,452 kg x 2,99 EUR/kg", "45,32 l x 1,799 EUR/l"
  var U = '(kg|ltr|liter|ml|g|l)(?![a-zäöüß])';
  var AMT = '(?:^|\\s)(\\d{1,4}(?:[.,]\\d{1,3})?)\\s*' + U + '\\.?\\s*';
  var PRICE = '(\\d{1,4}[.,]\\d{2,3})(?!\\d)\\s*(?:eur|€)?';
  var UQ_X_RE = new RegExp(AMT + '[x×*]\\s*' + PRICE + '(?:\\s*\\/\\s*' + U + ')?', 'i');
  // ohne "x", aber mit "/Einheit": "45,32 l 1,799 EUR/l"
  var UQ_NOX_RE = new RegExp(AMT + PRICE + '\\s*\\/\\s*' + U, 'i');
  // nur die Menge: "452 g", "45,32 Ltr", "Menge 45,32 L"
  var UQ_BARE_RE = new RegExp('^(?:menge:?\\s*)?(\\d{1,4}(?:[.,]\\d{1,3})?)\\s*' + U + '\\.?$', 'i');
  var TRAILING_PRICE_RE = /(-?(?:\d{1,3}(?:\.\d{3})+,\d{2}|\d{1,4}[.,]\d{2}))\s*(?:€|eur)?\s*(?:[A-D]|\*|[A-D]\s*\*)?\s*$/i;

  function normUnit(u) {
    u = u.toLowerCase();
    return u === 'ltr' || u === 'liter' ? 'l' : u;
  }
  function toNum(s) { return Math.round(parseFloat(s.replace(',', '.')) * 1000) / 1000; }
  // Preis je Einheit in 1/1000 EUR: "1,799" -> 1799, "2,99" -> 2990
  function toMills(s) {
    var m = /(\d{1,4})[.,](\d{1,3})/.exec(s);
    if (!m) return null;
    return parseInt(m[1], 10) * 1000 + parseInt((m[2] + '00').slice(0, 3), 10);
  }
  // Treffer von UQ_X_RE / UQ_NOX_RE (Gruppen: Menge, Einheit, Preis, Preiseinheit) oder UQ_BARE_RE (Menge, Einheit)
  function mkQty(amount, unit, priceStr, priceUnit) {
    var q = toNum(amount);
    var u = normUnit(unit);
    var pu = priceUnit ? normUnit(priceUnit) : null;
    var mills = null;
    if (priceStr) {
      if (pu || u === 'kg' || u === 'l') {
        pu = pu || u;
        mills = toMills(priceStr);
        if (u === 'g' && pu === 'kg') { q = Math.round(q) / 1000; u = 'kg'; }
        else if (u === 'ml' && pu === 'l') { q = Math.round(q) / 1000; u = 'l'; }
      }
    }
    var info = String(q).replace('.', ',') + ' ' + u;
    if (mills !== null) info += ' à ' + priceStr.replace('.', ',') + ' €/' + (pu || u);
    return { quantity: q, unit: u, mills: mills, per: mills !== null ? pu || u : null, info: info };
  }
  function applyQty(it, q) {
    it.quantity = q.quantity;
    it.unit = q.unit;
    if (q.mills !== null) {
      it.unit_price_mills = q.mills;
      it.price_cents = Math.round(q.mills / 10);
      it.price_per = q.per; // price_cents gilt je kg oder l, nicht je Packung
    }
    it.unit_info = q.info;
  }

  function detectFuelBrand(lines, hasProduct) {
    var head = lines.slice(0, 12).join('\n');
    var all = lines.join('\n');
    var ctx = hasProduct || FUEL_CONTEXT_RE.test(all);
    for (var pass = 0; pass < 2; pass++) {
      var hay = pass === 0 ? head : all;
      for (var i = 0; i < FUEL_BRANDS.length; i++) {
        var b = FUEL_BRANDS[i];
        if (b[0].test(hay) && (!b[2] || ctx)) return b[1];
      }
    }
    return null;
  }

  var NOT_NAME_RE = /(kassenbon|kassenzettel|rechnung|beleg|quittung|danke|willkommen|vielen|besuch|öffnung|www\.|http|@|\btel\b|\bfax\b|ust|steuer|datum|uhrzeit|kasse|\bbon\b|bon-?\s?nr|summe|mwst|zapf|s(ä|a|ae)ule|pumpe|terminal|girocard|kartenzahlung|kunden|filiale|\beur\b|str\.|stra(ß|ss)e|\bweg\b|platz|allee|ihr einkauf)/i;
  function guessMerchant(lines) {
    for (var i = 0; i < Math.min(lines.length, 8); i++) {
      var l = lines[i];
      if (NOT_NAME_RE.test(l) || STOP_RE.test(l) || TRAILING_PRICE_RE.test(l) || detectDate(l)) continue;
      if (/\d{3,}|\d[.:]\d/.test(l)) continue;
      var name = l.replace(/^[^a-zäöüß0-9]+|[^a-zäöüß0-9.]+$/gi, '').replace(/\s+/g, ' ').trim();
      if (name.length < 2 || name.length > 40 || letters(name) < 2) continue;
      if (name === name.toUpperCase()) {
        name = name.toLowerCase().replace(/(^|[\s-])([a-zäöüß])/g, function (m, p, c) { return p + c.toUpperCase(); });
      }
      return name;
    }
    return null;
  }

  function cleanTitle(s) {
    return s
      .replace(/^\s*\d{5,}\s*/, '') // Artikelnummer am Anfang
      .replace(/\s+\d{5,}\s*$/, '')
      .replace(/[*#]+/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  // Treue-Apps: Zeilen, die zeigen, dass an der Kasse eine App/Karte gescannt wurde
  // REWE-eBon (Stand 2025/26): "Mit diesem Einkauf hast du 0,83 EUR" / "REWE Bonus-Guthaben gesammelt:",
  // "Aktuelles Bonus-Guthaben: 7,66 EUR"; ältere eBons: "Eingesetztes REWE Guthaben", "Neues REWE Guthaben"
  var LOYALTY_RE = /(rewe\s*bonus|rewe\s+guthaben|bonus-?guthaben|\bbonus\b|payback|punkte|°\s*p\b|lidl\s*plus|deutschlandcard|kundenkarte)/i;
  var REDEEM_RE = /(eingel(ö|o|oe)st|einl(ö|o|oe)sung|eingesetzt|verrechnet|abgezogen)/i;
  var EARN_RE = /(gesammelt|gutgeschrieben|erhalten|sammelst|erhältst|erhaltst|\+\s*\d)/i;
  var BALANCE_RE = /((neues|aktuelles|dein|ihr)\s+(rewe\s+)?(bonus-?)?guthaben|guthaben\s*(neu|aktuell|gesamt)|kontostand|punktestand)/i;
  // Vorzeile nennt den Betrag ("Mit diesem Einkauf hast du 0,83 EUR")
  var EARN_LEAD_RE = /(einkauf|hast du|erhältst du|erhaltst du)/i;
  var POINTS_WORD_RE = /punkte|°\s*p\b/i;
  var PROGRAM_BY_CHAIN = { rewe: 'rewe', lidl: 'lidl_plus', dm: 'dm', rossmann: 'rossmann', netto: 'netto' };

  function amountIn(l) {
    var m = /(-?(?:\d{1,3}(?:\.\d{3})+,\d{2}|\d{1,4}[.,]\d{2}))/.exec(l);
    return m ? Math.abs(cents(m[1])) : null;
  }

  function pointsIn(l) {
    var m = /(\d{1,3}(?:\.\d{3})+|\d+)\s*(?:°\s*p\b|payback-?\s*punkte|punkte|pkt)/i.exec(l);
    return m ? parseInt(m[1].replace(/\./g, ''), 10) : null;
  }

  /** Bonus-/Punktezeilen eines Bons auswerten. */
  function parseLoyalty(lines, chain) {
    var out = { detected: false, program: null, lines: [] };
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i];
      var inBlock = out.detected && (EARN_RE.test(l) || REDEEM_RE.test(l) || BALANCE_RE.test(l));
      if (!LOYALTY_RE.test(l) && !inBlock) continue;
      out.detected = true;
      out.lines.push(l);
      if (/payback/i.test(l) || (l.indexOf('°') >= 0 && POINTS_WORD_RE.test(l))) out.program = 'payback';
      var amount = amountIn(l);
      // Betrag steht in der Vorzeile ("… hast du 0,83 EUR" / "… gesammelt:") oder in der Folgezeile
      if (amount === null && EARN_RE.test(l) && i > 0 && EARN_LEAD_RE.test(lines[i - 1])) amount = amountIn(lines[i - 1]);
      if (amount === null && i + 1 < lines.length && !LOYALTY_RE.test(lines[i + 1])) amount = amountIn(lines[i + 1]);
      var pts = pointsIn(l);
      if (BALANCE_RE.test(l)) {
        if (POINTS_WORD_RE.test(l) && pts !== null) out.balance_points = pts;
        else if (amount !== null) out.balance_cents = amount;
      } else if (REDEEM_RE.test(l)) {
        if (amount !== null) out.redeemed_cents = (out.redeemed_cents || 0) + amount;
      } else if (pts !== null) {
        out.points = (out.points || 0) + pts;
      } else if (EARN_RE.test(l) && amount !== null) {
        out.earned_cents = (out.earned_cents || 0) + amount;
      }
    }
    if (!out.program && chain) out.program = PROGRAM_BY_CHAIN[chain] || null;
    return out;
  }

  function parseReceipt(text, nowIso) {
    var raw = fixDigits(String(text || '').replace(/\r/g, ''));
    var lines = raw.split('\n').map(function (l) { return l.replace(/\s+/g, ' ').trim(); }).filter(Boolean);
    var items = [];
    // Zeilen mit Betrag, die kein Artikel sind (Pfand, Leergut, Rabatt ohne
    // Artikel, Unlesbares). Für den Preisvergleich egal, fürs Ausgabenbuch nicht.
    var extras = [];
    var total = null;
    var pendingQty = null;

    for (var i = 0; i < lines.length; i++) {
      var l = lines[i];
      if (STOP_RE.test(l) && !(items.length === 0 && !TRAILING_PRICE_RE.test(l))) {
        var t = TRAILING_PRICE_RE.exec(l);
        if (t) total = cents(t[1]);
        break;
      }
      var prev = items.length > 0 ? items[items.length - 1] : null;

      // Menge mit Einheit (kg, g, l, ml): eigene Zeile oder Teil der Artikelzeile
      var uq = UQ_X_RE.exec(l) || UQ_NOX_RE.exec(l);
      var ub = uq ? null : UQ_BARE_RE.exec(l);
      var uqty = null;
      if (uq) {
        uqty = mkQty(uq[1], uq[2], uq[3], uq[4]);
        var restU = l.replace(uq[0], ' ').replace(/\s+/g, ' ').trim();
        if (letters(restU.replace(/eur|€|stk/gi, '')) < 3) {
          // Mengenzeile ohne Text: gehört zum Artikel davor (oder danach)
          if (prev) applyQty(prev, uqty);
          else pendingQty = { uq: uqty };
          continue;
        }
        l = restU; // Artikelzeile mit Menge: Rest wie gewohnt auswerten
      } else if (ub) {
        uqty = mkQty(ub[1], ub[2]);
        if (prev) applyQty(prev, uqty);
        else pendingQty = { uq: uqty };
        continue;
      }

      var q = uqty ? null : QTY_RE.exec(l);
      var qty = null;
      var unit = null;
      if (q) { qty = parseInt(q[1], 10); unit = cents(q[2]); }
      else if (!uqty) {
        var q2 = QTY_RE2.exec(l);
        if (q2) { qty = parseInt(q2[2], 10); unit = cents(q2[1]); }
      }
      var rest = l.replace(QTY_RE, ' ').replace(QTY_RE2, ' ');
      if (qty && letters(rest.replace(/stk|stück|eur/gi, '')) < 3) {
        // Mengenzeile ohne Text: gehört zum Artikel davor (oder danach)
        if (prev && !prev.unit_info) {
          prev.price_cents = unit;
          prev.unit_info = qty + ' × ' + (unit / 100).toFixed(2).replace('.', ',') + ' €';
          prev.quantity = qty;
          prev.unit = 'stk';
          prev.unit_price_mills = unit * 10;
        } else {
          pendingQty = { qty: qty, unit: unit };
        }
        continue;
      }

      var m = TRAILING_PRICE_RE.exec(l);
      if (!m) continue;
      var lineCents = cents(m[1]);
      var title = cleanTitle(l.slice(0, m.index).replace(QTY_RE, ' ').replace(QTY_RE2, ' '));

      if (LEERGUT_RE.test(title) || (lineCents < 0 && PFAND_RE.test(title))) {
        extras.push({ title: title, line_cents: -Math.abs(lineCents), kind: 'leergut' });
        continue;
      }
      if (PFAND_RE.test(title)) {
        extras.push({ title: title, line_cents: lineCents, kind: 'pfand' });
        continue;
      }
      if (lineCents > 0 && isDiscountTitle(title)) lineCents = -lineCents;
      if (lineCents < 0) {
        // Rabattzeile verrechnet sich mit dem Artikel davor
        if (prev) {
          var perUnit = Math.round(lineCents / (prev.quantity || 1));
          prev.price_cents = Math.max(1, prev.price_cents + perUnit);
          if (prev.unit_price_mills) prev.unit_price_mills = Math.max(10, prev.unit_price_mills + perUnit * 10);
          prev.line_cents += lineCents;
          prev.discounted = true; // kein Normalpreis mehr
          prev.unit_info = (prev.unit_info ? prev.unit_info + ', ' : '') + 'mit Rabatt';
        } else {
          extras.push({ title: title || 'Rabatt', line_cents: lineCents, kind: 'rabatt' });
        }
        continue;
      }
      if (SKIP_RE.test(title) || letters(title) < 3) {
        // Betrag ohne lesbaren Artikel: fürs Ausgabenbuch sichtbar halten
        // Nur unlesbare Zeilen mit Betrag, nicht Kopf-/Zahlungszeilen (Tel., Kasse …)
        if (lineCents > 0 && !SKIP_RE.test(title)) extras.push({ title: title || '?', line_cents: lineCents, kind: 'unbekannt' });
        continue;
      }

      var item = { title: title, price_cents: lineCents, line_cents: lineCents, unit_info: null, quantity: 1 };
      if (uqty) {
        applyQty(item, uqty);
      } else if (qty && unit) {
        item.price_cents = unit;
        item.quantity = qty;
        item.unit = 'stk';
        item.unit_price_mills = unit * 10;
        item.unit_info = qty + ' × ' + (unit / 100).toFixed(2).replace('.', ',') + ' €';
      } else if (pendingQty && pendingQty.uq) {
        applyQty(item, pendingQty.uq);
      } else if (pendingQty) {
        item.price_cents = pendingQty.unit;
        item.quantity = pendingQty.qty;
        item.unit = 'stk';
        item.unit_price_mills = pendingQty.unit * 10;
        item.unit_info = pendingQty.qty + ' × ' + (pendingQty.unit / 100).toFixed(2).replace('.', ',') + ' €';
      }
      pendingQty = null;
      items.push(item);
    }

    var sum = items.reduce(function (a, it) { return a + it.line_cents; }, 0);
    var date = detectDate(raw);
    var hasFuelProduct = items.some(function (it) { return FUEL_PRODUCT_RE.test(it.title); });
    var brand = detectFuelBrand(lines, hasFuelProduct);
    var chain = brand ? 'other' : detectChain(raw);
    var merchant = brand;
    if (!brand && !chain) merchant = guessMerchant(lines);
    items.forEach(function (it) {
      if (FUEL_PRODUCT_RE.test(it.title) && (brand || it.unit === 'l')) it.category = 'tanken';
    });
    return {
      chain: chain || 'other',
      merchant: merchant || null,
      loyalty: parseLoyalty(lines, chain || null),
      date: date || (nowIso || new Date().toISOString()).slice(0, 10),
      date_guessed: !date,
      items: items.filter(function (it) { return it.price_cents > 0; }),
      extras: extras,
      total_cents: total,
      items_sum_cents: sum
    };
  }

  var api = { parseReceipt: parseReceipt, parseLoyalty: parseLoyalty, detectChain: detectChain, detectDate: detectDate };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.BonParser = api;
})(this);

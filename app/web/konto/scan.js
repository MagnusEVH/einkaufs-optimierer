/*
 * Texterkennung direkt in der App (tesseract.js, erst bei Bedarf geladen).
 * Die Flutter-App übergibt die Bild-Adresse (blob:) eines gewählten Fotos.
 * Das Bild verlässt das Gerät nicht.
 *
 * window.eoScanBalance(imageUrl, kind) -> Promise<string|null>
 *   Guthaben-Scan. kind: 'euro' | 'points'
 *   Ergebnis: JSON {"value_cents":1279,"line":"…"} oder {"points":1234,…}, sonst null
 *
 * window.eoScanList(imageUrl) -> Promise<string>
 *   Zettel-Foto: erkannte Zeilen (eine pro Zeile), unsichere Zeilen und
 *   Krümel weggelassen. Leer, wenn nichts Lesbares drauf ist.
 */
(function (root) {
  'use strict';
  // Vom eigenen Server (web/vendor/), nichts kommt von Dritten
  function vendor(file) { return new URL('vendor/tesseract' + file, document.baseURI).href; }
  // Unter dieser Sicherheit (0–100) ist eine Zeile meist Rauschen oder Handschrift
  var MIN_CONFIDENCE = 45;
  // … außer ein Wort darin ist sicher erkannt
  var MIN_WORD_CONFIDENCE = 75;
  // Größere Fotos werden verkleinert: schneller auf dem Handy, Erkennung gleich gut
  var MAX_SIDE = 2000;

  /**
   * Zeilen der Texterkennung ([{text, confidence}]) zu Listentext.
   * Rein, ohne Browser, damit testbar (backend_tests/test_zettel_scan.js).
   */
  function listText(lines) {
    var out = [];
    (lines || []).forEach(function (l) {
      var t = String((l && l.text) || '').replace(/\s+/g, ' ').trim();
      if (!t) return;
      if (typeof l.confidence === 'number' && l.confidence < MIN_CONFIDENCE && bestWord(l) < MIN_WORD_CONFIDENCE) return;
      var letters = (t.match(/[A-Za-zÄÖÜäöüß]/g) || []).length;
      if (letters < 2) return; // "|", "—", "1." …
      var visible = t.replace(/\s/g, '').length;
      if (letters / visible < 0.5) return; // ")/|~ Ma ="
      // "ı kg" / "I kg": die Erkennung liest eine 1 vor einer Einheit als i/I
      t = t.replace(/(^|\s)[ıI|](?=\s*(?:kg|g|l|ml|x|stk|st|pck|pkg)\b)/gi, '$11');
      out.push(t);
    });
    // Kästchen vor jeder Zeile (☐) liest die Erkennung als "I", "1", "0", "HL" …
    // Nur entfernen, wenn das bei den meisten Zeilen so ist: ein einzelnes
    // "1 Milch" ist eine Menge.
    var boxed = out.filter(function (t) { return BOX.test(t); }).length;
    if (out.length >= 3 && boxed * 2 >= out.length) {
      out = out.map(function (t) { return t.replace(BOX, ''); });
    }
    return out.join('\n');
  }
  // 1–2 Zeichen, wie ein gelesenes Kästchen aussieht, dann Leerzeichen und Text
  var BOX = /^(?:[IlL|!1iO0oDQCc\[\]()□☐]{1,2}|H[LJIl]?|[LJ]{1,2})\s+(?=\S)/;

  // Sicherstes echtes Wort (ab 3 Buchstaben) der Zeile. Ein mitgelesenes
  // Kästchen drückt die Zeilen-Sicherheit, das Wort selbst ist aber klar.
  function bestWord(line) {
    var best = 0;
    (line.words || []).forEach(function (w) {
      var letters = (String(w.text || '').match(/[A-Za-zÄÖÜäöüß]/g) || []).length;
      if (letters >= 3 && w.confidence > best) best = w.confidence;
    });
    return best;
  }

  var api = { listText: listText, MIN_CONFIDENCE: MIN_CONFIDENCE };
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
    return;
  }

  function loadTesseract() {
    if (root.Tesseract) return Promise.resolve(root.Tesseract);
    return new Promise(function (resolve, reject) {
      var s = document.createElement('script');
      s.src = vendor('/tesseract.min.js');
      s.onload = function () { resolve(root.Tesseract); };
      s.onerror = function () { reject(new Error('Texterkennung konnte nicht geladen werden (Internet nötig)')); };
      document.head.appendChild(s);
    });
  }

  /** Foto laden, verkleinern, grau machen. Bei Fehlern das Original. */
  function prepare(imageUrl) {
    return new Promise(function (resolve) {
      var img = new Image();
      img.onload = function () {
        try {
          var scale = Math.min(1, MAX_SIDE / Math.max(img.naturalWidth, img.naturalHeight));
          var c = document.createElement('canvas');
          c.width = Math.round(img.naturalWidth * scale);
          c.height = Math.round(img.naturalHeight * scale);
          var ctx = c.getContext('2d');
          ctx.filter = 'grayscale(1) contrast(1.3)';
          ctx.drawImage(img, 0, 0, c.width, c.height);
          resolve(c);
        } catch (e) {
          resolve(imageUrl);
        }
      };
      img.onerror = function () { resolve(imageUrl); };
      img.src = imageUrl;
    });
  }

  async function recognize(image) {
    var T = await loadTesseract();
    var worker = await T.createWorker('deu', 1, { workerPath: vendor('/worker.min.js'), corePath: vendor(''), langPath: vendor('') });
    try {
      return (await worker.recognize(image)).data;
    } finally {
      await worker.terminate();
    }
  }

  root.eoScanBalance = async function (imageUrl, kind) {
    var data = await recognize(imageUrl);
    var found = root.KontoParser.parseBalance(data.text, kind);
    return found ? JSON.stringify(found) : null;
  };

  root.eoScanList = async function (imageUrl) {
    var data = await recognize(await prepare(imageUrl));
    return listText(data.lines || []);
  };
})(this);

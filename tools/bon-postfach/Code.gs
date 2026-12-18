// tools/bon-postfach/Code.gs
//
// Google-Apps-Script für das Projekt-Postfach (Gmail): holt weitergeleitete
// eBons ab und schickt die PDFs an die Funktion `bon-eingang`.
//
// Einrichten (einmal, im Projekt-Google-Konto):
// 1. script.google.com → Neues Projekt → diesen Inhalt einfügen
// 2. Projekteinstellungen → Skripteigenschaften:
//      BON_URL     = https://<projekt>.supabase.co/functions/v1/bon-eingang
//      BON_SECRET  = derselbe Wert wie das Supabase-Secret BON_EINGANG_SECRET
//      SUPABASE_KEY = der öffentliche Key (sb_publishable_…), nur für das Gateway
// 3. einmal `abholen` ausführen und die Gmail-Rechte bestätigen
// 4. Trigger → zeitgesteuert, alle 10 Minuten, Funktion `abholen`
//
// Verarbeitet nur Mails an <postfach>+<code>@… mit PDF-Anhang. Erledigte
// Unterhaltungen bekommen das Label "bon-eingang/erledigt" und landen im
// Papierkorb (Gmail löscht sie nach 30 Tagen endgültig).

var LABEL = 'bon-eingang/erledigt';

function abholen() {
  var props = PropertiesService.getScriptProperties();
  var url = props.getProperty('BON_URL');
  var secret = props.getProperty('BON_SECRET');
  var key = props.getProperty('SUPABASE_KEY');
  if (!url || !secret || !key) throw new Error('Skripteigenschaften BON_URL, BON_SECRET, SUPABASE_KEY fehlen');

  var label = GmailApp.getUserLabelByName(LABEL) || GmailApp.createLabel(LABEL);
  var threads = GmailApp.search('has:attachment filename:pdf newer_than:7d -label:' + LABEL.replace('/', '-'), 0, 20);
  threads.forEach(function (thread) {
    var ok = true;
    thread.getMessages().forEach(function (msg) {
      var to = [msg.getTo(), msg.getCc(), msg.getHeader('Delivered-To')].join(',');
      if (!/\+[a-f0-9]{12}@/i.test(to)) return;
      var files = msg.getAttachments({ includeInlineImages: false }).filter(function (a) {
        return a.getContentType() === 'application/pdf' || /\.pdf$/i.test(a.getName());
      }).slice(0, 5).map(function (a) {
        return { filename: a.getName(), content_type: a.getContentType(), base64: Utilities.base64Encode(a.getBytes()) };
      });
      if (!files.length) return;
      var res = UrlFetchApp.fetch(url, {
        method: 'post',
        contentType: 'application/json',
        headers: { 'x-bon-secret': secret, apikey: key },
        payload: JSON.stringify({ to: to.split(','), subject: msg.getSubject(), attachments: files }),
        muteHttpExceptions: true,
      });
      // 5xx: beim nächsten Lauf noch einmal versuchen
      if (res.getResponseCode() >= 500) ok = false;
    });
    if (ok) {
      thread.addLabel(label);
      thread.moveToTrash();
    }
  });
}

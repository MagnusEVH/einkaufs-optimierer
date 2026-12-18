import 'package:web/web.dart' as web;

/// Schlüssel, den bon.html liest (dort gleich benannt).
const bonPdfKey = 'bon_postfach_pdf';

bool stashBonPdf(String base64) {
  try {
    web.window.sessionStorage.setItem(bonPdfKey, base64);
    return true;
  } catch (_) {
    return false; // Speicher voll oder gesperrt
  }
}

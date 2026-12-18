// app/lib/core/services/receipt_inbox_service.dart
//
// Bon-Postfach: eBon-Mails an postfach+CODE@… weiterleiten, die PDFs landen
// im Konto (Tabelle receipt_inbox, Funktion `bon-eingang`). Die App zeigt die
// Adresse und reicht offene PDFs an bon.html weiter (gleicher Leser wie beim
// Hochladen). Ohne Konto, im Demo-Modus oder ohne konfigurierte Adresse aus.

import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import 'supabase_service.dart';

class InboxReceipt {
  final String id;
  final DateTime receivedAt;
  final String? subject;
  final String? filename;
  const InboxReceipt({required this.id, required this.receivedAt, this.subject, this.filename});

  static InboxReceipt? fromJson(Map<String, dynamic> j) {
    final id = j['id'], at = j['received_at'];
    if (id is! String || at is! String) return null;
    final t = DateTime.tryParse(at);
    if (t == null) return null;
    return InboxReceipt(
      id: id,
      receivedAt: t.toLocal(),
      subject: j['subject'] is String ? j['subject'] as String : null,
      filename: j['filename'] is String ? j['filename'] as String : null,
    );
  }

  String get title => subject ?? filename ?? 'eBon';
}

/// "postfach@gmail.com" + Code → "postfach+code@gmail.com" (null bei Unsinn).
String? forwardAddress(String base, String code) {
  final b = base.trim();
  final at = b.indexOf('@');
  if (at <= 0 || at != b.lastIndexOf('@') || at == b.length - 1) return null;
  if (!RegExp(r'^[a-f0-9]{12}$').hasMatch(code)) return null;
  final local = b.substring(0, at).split('+').first;
  return '$local+$code${b.substring(at)}';
}

/// Zugriff auf den Server. Austauschbar für Tests.
class ReceiptInboxApi {
  const ReceiptInboxApi();

  String get baseAddress => AppConfig.receiptInboxAddress;

  bool get available => baseAddress.isNotEmpty && !SupabaseService.isDemoMode && SupabaseService.isSignedIn;

  /// Eigener Postfach-Code (renew = neuer Code, der alte gilt nicht mehr).
  Future<String?> code({bool renew = false}) async {
    final c = SupabaseService.client;
    if (c == null) return null;
    try {
      final r = await c.rpc('my_receipt_inbox_code', params: {'renew': renew});
      return r is String ? r : null;
    } catch (e) {
      // Migration noch nicht eingespielt oder offline
      debugPrint('Bon-Postfach: kein Code ($e)');
      return null;
    }
  }

  /// Offene eBons, neueste zuerst (ohne PDF, das kommt erst beim Einlesen).
  Future<List<InboxReceipt>> pending() async {
    final c = SupabaseService.client;
    if (c == null) return const [];
    try {
      final rows = await c.from('receipt_inbox').select('id, received_at, subject, filename').order('received_at', ascending: false);
      return [for (final r in rows) if (InboxReceipt.fromJson(r) case final x?) x];
    } catch (e) {
      debugPrint('Bon-Postfach: nicht geladen ($e)');
      return const [];
    }
  }

  /// PDF holen und aus dem Postfach entfernen. null, wenn es nicht klappt.
  Future<String?> take(String id) async {
    final c = SupabaseService.client;
    if (c == null) return null;
    try {
      final row = await c.from('receipt_inbox').select('pdf_base64').eq('id', id).maybeSingle();
      final pdf = row?['pdf_base64'];
      if (pdf is! String) return null;
      await c.from('receipt_inbox').delete().eq('id', id);
      return pdf;
    } catch (e) {
      debugPrint('Bon-Postfach: Einlesen fehlgeschlagen ($e)');
      return null;
    }
  }
}

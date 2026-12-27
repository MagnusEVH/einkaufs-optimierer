// app/lib/core/services/participant_service.dart
//
// Teilnehmer einer Gruppe fürs Aufteilen (Tabelle participants). Alle
// Geldbeträge zeigen auf die Teilnehmer-ID, nicht aufs Konto: Ehemalige
// bleiben mit Namen stehen („Lisa (ehemaliges Mitglied)“). Nur mit Konto;
// ohne Konto oder im Demo-Modus gibt es keine Gruppen.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

@immutable
class Participant {
  final String id;
  final String householdId;
  final String? userId;
  final String name;
  final DateTime? leftAt;
  final bool isMe;

  const Participant({
    required this.id,
    required this.householdId,
    required this.name,
    this.userId,
    this.leftAt,
    this.isMe = false,
  });

  /// Konto gelöscht, ohne vorher auszutreten: Der Server leert user_id, left_at
  /// bleibt dabei meist leer. Aktive ohne Konto gibt es nicht, Teilnehmer
  /// entstehen nur aus Mitgliedschaften.
  bool get accountDeleted => userId == null && leftAt == null;

  /// Ausgetreten oder Konto gelöscht, wie private.check_participant auf dem Server.
  bool get isFormer => leftAt != null || accountDeleted;

  /// Name zur Anzeige, Ehemalige gekennzeichnet.
  String get label => isFormer ? '$name (ehemaliges Mitglied)' : name;

  /// Kürzel für Chips (bis zu zwei Buchstaben).
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    String first(String w, int n) => String.fromCharCodes(w.runes.take(n));
    if (parts.length == 1) return first(parts.first, 2).toUpperCase();
    return (first(parts.first, 1) + first(parts.last, 1)).toUpperCase();
  }

  factory Participant.fromJson(Map<String, dynamic> m, {String? me}) => Participant(
        id: m['id'].toString(),
        householdId: m['household_id'].toString(),
        userId: m['user_id']?.toString(),
        name: (m['display_name'] ?? '').toString().trim().isEmpty ? 'Unbekannt' : m['display_name'].toString(),
        leftAt: m['left_at'] == null ? null : DateTime.tryParse(m['left_at'].toString()),
        isMe: me != null && m['user_id']?.toString() == me,
      );
}

/// Server-Zugang, austauschbar für Tests.
abstract class ParticipantApi {
  String? get userId;
  Future<List<Map<String, dynamic>>> fetch(String householdId);
}

class SupabaseParticipantApi implements ParticipantApi {
  @override
  String? get userId => SupabaseService.isSignedIn ? SupabaseService.currentUser!.id : null;

  SupabaseClient get _c => SupabaseService.client!;

  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async {
    if (userId == null) return const [];
    final rows = await _c
        .from('participants')
        .select('id, household_id, user_id, display_name, joined_at, left_at')
        .eq('household_id', householdId)
        .order('joined_at');
    return rows.map((r) => r.cast<String, dynamic>()).toList();
  }
}

final participantApiProvider = Provider<ParticipantApi>((ref) => SupabaseParticipantApi());

/// Teilnehmer einer Gruppe: aktuelle zuerst (ich vorne), dann Ehemalige.
final participantsProvider = FutureProvider.family<List<Participant>, String>((ref, householdId) async {
  final api = ref.watch(participantApiProvider);
  final me = api.userId;
  final list = (await api.fetch(householdId)).map((m) => Participant.fromJson(m, me: me)).toList();
  return sortParticipants(list);
});

@visibleForTesting
List<Participant> sortParticipants(List<Participant> list) {
  int rank(Participant p) => p.isMe ? 0 : (p.isFormer ? 2 : 1);
  return [...list]..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}

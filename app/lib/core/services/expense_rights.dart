// app/lib/core/services/expense_rights.dart
//
// Rechte bei Gruppenausgaben (Magnus 25.12.), nur für die Anzeige: Knöpfe
// ausgrauen und erklären. Durchgesetzt werden sie auf dem Server
// (Migration 20261225000002_gruppenrechte.sql).
// - Owner schaltet je Gruppe: alle dürfen alles, oder nur Owner/Admins.
//   Dann tragen Mitglieder nur eigene Bons mit sich als Zahler ein.
// - Ausgleiche: nur Beteiligte (Zahler, Empfänger) oder Owner/Admins.

import '../models/purchase.dart';
import 'household_service.dart';

class ExpenseRights {
  ExpenseRights._();

  /// Darf ich bei neuen Bons jemand anderen als Zahler eintragen?
  static bool canChoosePayer(Household h) => h.canManageExpenses;

  /// Darf ich diesen Gruppenbeleg ändern oder löschen? Ohne [Purchase.createdBy]
  /// hat ihn der Server noch nicht, dann ist er auf diesem Handy entstanden.
  static bool canEditPurchase(Household h, Purchase p, String? myUserId) =>
      h.canManageExpenses || (myUserId != null && (p.createdBy == myUserId || (p.createdBy == null && p.sync != SyncState.synced)));

  /// Darf ich einen Ausgleich zwischen [from] und [to] eintragen oder löschen?
  static bool canSettle(Household h, String? myParticipant, String from, String to) =>
      h.isAdmin || (myParticipant != null && (myParticipant == from || myParticipant == to));

  static const onlyAdmins = 'In dieser Gruppe legen nur Admins fest, wer bezahlt hat.';
  static const onlyInvolved = 'Nur Beteiligte oder Admins dürfen Ausgleiche ändern.';
}

// app/lib/features/shopping_list/list_strips.dart
//
// Hinweisstreifen über der Liste: laufender Einkauf, Abgleich, Angebote.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_navigation.dart';
import '../../core/models/store.dart';
import '../../core/services/household_service.dart';
import '../../core/services/list_sync.dart';
import '../../core/services/wallet_service.dart';
import '../../core/theme/app_theme.dart';
import '../account/account_screen.dart';
import '../trip/trip_controller.dart';
import '../trip/trip_screen.dart';
import 'shopping_list_controller.dart';

const _stripText = TextStyle(fontSize: 14, height: 1.3, color: AppColors.primary);

/// Gemeinsame Form der Streifen, mit Abstand nach unten.
class _Strip extends StatelessWidget {
  final Color color;
  final bool outlined;
  final double minHeight;
  final VoidCallback? onTap;
  final List<Widget> children;
  const _Strip({
    super.key,
    required this.color,
    this.outlined = false,
    this.minHeight = 48,
    this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s),
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.medium,
            side: outlined ? const BorderSide(color: AppColors.marineLine) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                child: Row(children: [
                  for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.s), c],
                ]),
              ),
            ),
          ),
        ),
      );
}

class _StripLink extends StatelessWidget {
  final String text;
  final Color color;
  const _StripLink(this.text, {this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(text, style: TextStyle(fontSize: 14, fontFamily: AppText.strong, fontWeight: FontWeight.w500, color: color)),
        Icon(Icons.chevron_right, size: 20, color: color),
      ]);
}

/// Hinweis auf einen laufenden Einkauf.
class TripStrip extends StatelessWidget {
  final ShoppingTrip trip;
  const TripStrip({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final stop = trip.stops.isEmpty ? null : trip.stops[trip.currentStop.clamp(0, trip.stops.length - 1)];
    return _Strip(
      color: AppColors.bordeaux,
      minHeight: 60,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TripScreen())),
      children: [
        const Icon(Icons.shopping_cart_checkout_rounded, color: Colors.white),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Einkauf läuft', style: TextStyle(color: Colors.white, fontSize: 16, fontFamily: AppText.strong, fontWeight: FontWeight.w500)),
            Text(
              '${trip.doneCount} von ${trip.totalCount} im Wagen${stop != null ? ' · ${stop.name}' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ]),
        ),
        const _StripLink('Fortsetzen', color: Colors.white),
      ],
    );
  }
}

/// Wie aktuell sind die Angebote je Kette? Tippen öffnet die Wochenrunde.
class OfferStrip extends StatelessWidget {
  const OfferStrip({super.key});

  static const _chains = [
    SupermarketChain.rewe,
    SupermarketChain.lidl,
    SupermarketChain.aldi_sued,
    SupermarketChain.netto,
    SupermarketChain.dm,
    SupermarketChain.rossmann,
  ];

  static String _short(SupermarketChain c) => switch (c) {
        SupermarketChain.aldi_sued => 'ALDI',
        SupermarketChain.aldi_nord => 'ALDI Nord',
        SupermarketChain.dm => 'dm',
        _ => c.displayName,
      };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: WalletService.offersRevision,
      builder: (context, _, __) {
        final now = DateTime.now();
        final latest = <SupermarketChain, DateTime>{};
        for (final o in WalletService.weeklyOffers) {
          if (!o.id.startsWith('imp-') || !o.isValidAt(now) || o.validTo == null) continue;
          final cur = latest[o.chain];
          if (cur == null || o.validTo!.isAfter(cur)) latest[o.chain] = o.validTo!;
        }
        final missing = _chains.where((c) => !latest.containsKey(c)).length;
        return _Strip(
          color: missing == 0 ? AppColors.sky : AppColors.surface,
          outlined: missing > 0,
          onTap: () => AppTab.current.value = AppTab.offers,
          children: [
            const Icon(Icons.local_offer_outlined, size: 18, color: AppColors.primary),
            Expanded(
              child: Text(
                latest.isEmpty
                    ? 'Noch keine Angebote übernommen'
                    : [
                        // Geschützte Leerzeichen: „bis 3.1.“ bricht nicht um
                        for (final c in _chains)
                          if (latest.containsKey(c)) '${_short(c)}\u00A0bis\u00A0${latest[c]!.day}.${latest[c]!.month}.',
                        if (missing > 0) '$missing\u00A0${missing == 1 ? 'Kette' : 'Ketten'}\u00A0offen',
                      ].join(' · '),
                style: _stripText,
              ),
            ),
            _StripLink(missing == 0 ? 'aktuell' : 'Wochenrunde'),
          ],
        );
      },
    );
  }
}

/// Zustand der gemeinsamen Liste: übernehmen, offline, abgemeldet, neu laden.
/// Unsichtbar, solange alles stimmt.
class SyncStrip extends ConsumerWidget {
  const SyncStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(shoppingListProvider);
    if (!st.shared) return const SizedBox.shrink();
    final ctrl = ref.read(shoppingListProvider.notifier);
    final household = ref.watch(householdProvider).current?.name ?? 'den Haushalt';

    Widget bar(String text,
            {Color color = AppColors.sand, Color ink = AppColors.primary, bool outlined = false, bool stacked = false, List<Widget> actions = const []}) =>
        _Strip(
          key: const Key('sync_bar'),
          color: color,
          outlined: outlined,
          children: stacked
              ? [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: AppSpace.s),
                        child: Text(text, style: _stripText.copyWith(color: ink)),
                      ),
                      Wrap(alignment: WrapAlignment.end, spacing: AppSpace.s, children: actions),
                    ]),
                  ),
                ]
              : [
                  Expanded(child: Text(text, style: _stripText.copyWith(color: ink))),
                  ...actions,
                ],
        );

    if (st.needsReload) {
      return bar('Es gibt eine neue Version. Bitte die App neu laden.',
          color: AppColors.warningSoft, ink: AppColors.warningDeep, outlined: true);
    }
    if (st.problem == SyncProblem.signedOut) {
      return bar('Anmeldung abgelaufen. Deine Änderungen bleiben auf dem Gerät.',
          color: AppColors.warningSoft, ink: AppColors.warningDeep, outlined: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
              child: const Text('Anmelden'),
            ),
          ]);
    }
    if (st.problem == SyncProblem.offline) {
      final n = st.pendingCount;
      return bar(
          n == 0
              ? 'Offline. Du siehst den letzten Stand.'
              : 'Offline. ${n == 1 ? '1 Änderung wartet und geht' : '$n Änderungen warten und gehen'} raus, sobald wieder Netz da ist.',
          actions: [TextButton(onPressed: ctrl.syncNow, child: const Text('Erneut'))]);
    }
    if (st.importable > 0) {
      return bar(
          '${st.importable == 1 ? '1 Artikel' : '${st.importable} Artikel'} von diesem Gerät in „$household“ übernehmen?',
          color: AppColors.sky,
          stacked: true, // zwei Knöpfe lassen dem Text am kleinen Handy keinen Platz
          actions: [
            TextButton(key: const Key('import_no'), onPressed: ctrl.declineImport, child: const Text('Nein')),
            TextButton(key: const Key('import_yes'), onPressed: ctrl.importLocal, child: const Text('Übernehmen')),
          ]);
    }
    if (st.errorMessage != null) return bar(st.errorMessage!, color: AppColors.dangerSoft, ink: AppColors.danger);
    return const SizedBox.shrink();
  }
}

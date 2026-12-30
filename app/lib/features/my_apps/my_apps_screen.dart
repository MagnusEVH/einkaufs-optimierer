// app/lib/features/my_apps/my_apps_screen.dart
//
// Meine Apps: Händler-Apps öffnen (für den QR-Code an der Kasse) und Punkte
// bzw. Guthaben per Scan erfassen. Kein Login, kein Zugriff auf fremde Apps:
// Stand kommt aus einem Screenshot der Guthaben-Seite oder vom Kassenbon.

import 'package:flutter/material.dart';
import '../../core/services/app_links.dart';
import '../../core/services/loyalty_service.dart';
import '../../core/theme/app_theme.dart';
import '../stores_map/chain_style.dart';
import 'balance_scan_flow.dart';

class MyAppsScreen extends StatelessWidget {
  const MyAppsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meine Apps')),
      body: ValueListenableBuilder<int>(
        valueListenable: LoyaltyService.revision,
        builder: (context, _, __) => ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.m),
              decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: AppRadius.medium),
              child: const Text(
                'Tippe „App öffnen“, um an der Kasse den Code der Händler-App zu zeigen. '
                'Punkte und Guthaben liest die App per Scan: Screenshot der Guthaben-Seite oder Kassenbon. '
                'Es gibt keinen Login und keine Verbindung zu den Händlern.',
                style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.ink),
              ),
            ),
            const SizedBox(height: AppSpace.m),
            for (final p in LoyaltyService.programs) ...[
              ProgramCard(program: p),
              const SizedBox(height: AppSpace.m),
            ],
            const _ScreenshotHelp(),
          ],
        ),
      ),
    );
  }
}

String _date(DateTime d) => '${d.day}.${d.month}.${d.year}';
String _shortDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';

Color _programColor(LoyaltyProgram p) => p.chains.isEmpty ? const Color(0xFF0046AA) : chainColorFor(p.chains.first);

String _balanceText(LoyaltyBalance b) {
  if (b.valueCents != null) return euro(b.valueCents!);
  final pts = b.points ?? 0;
  final grouped = pts.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '$grouped Pkt.';
}

/// „Deine Karten“: waagerecht wischbare Leiste der Händler-Apps oben im
/// Angebote-Tab. Antippen öffnet die volle Karte (App öffnen, Scannen).
class LoyaltyStrip extends StatelessWidget {
  const LoyaltyStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LoyaltyService.revision,
      builder: (context, _, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Expanded(child: Text('Deine Karten', style: AppText.section)),
            TextButton(
              key: const Key('loyalty-all'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyAppsScreen())),
              child: const Text('Alle ›'),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            height: 128,
            child: ListView.separated(
              key: const Key('loyalty-strip'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: LoyaltyService.programs.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpace.s),
              itemBuilder: (context, i) => _MiniCard(program: LoyaltyService.programs[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final LoyaltyProgram program;
  const _MiniCard({required this.program});

  @override
  Widget build(BuildContext context) {
    final color = _programColor(program);
    final balance = LoyaltyService.balance(program.id);
    final checkout = LoyaltyService.lastCheckout(program.id);
    final forgot = checkout != null && !checkout.scanned;

    final Widget value;
    final String sub;
    if (program.balanceKind == null) {
      value = Text(program.benefit, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.small.copyWith(color: AppColors.ink));
      sub = 'App öffnen';
    } else if (balance == null) {
      value = Text('–', style: AppText.figure.copyWith(fontSize: 22, color: AppColors.inkSubtle));
      sub = 'Noch nicht gescannt';
    } else {
      value = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(_balanceText(balance), style: AppText.figure.copyWith(fontSize: 22)),
      );
      sub = 'Stand ${_shortDate(balance.at)}';
    }

    return SizedBox(
      width: 150,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.large, side: const BorderSide(color: AppColors.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('loyalty-${program.id}'),
          onTap: () => showProgramSheet(context, program),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 4, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.m),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: color,
                      child: Text(program.name.substring(0, 1),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
                    ),
                    const SizedBox(width: AppSpace.s),
                    Expanded(child: Text(program.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 14))),
                    if (forgot)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: AppColors.warning, shape: BoxShape.circle),
                      ),
                  ]),
                  const Spacer(),
                  value,
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.tiny.copyWith(color: AppColors.inkSubtle)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Volle Programmkarte als Blatt von unten (aus der Karten-Leiste).
Future<void> showProgramSheet(BuildContext context, LoyaltyProgram program) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ValueListenableBuilder<int>(
            valueListenable: LoyaltyService.revision,
            builder: (_, __, ___) => ProgramCard(program: program),
          ),
        ]),
      ),
    ),
  );
}

class ProgramCard extends StatelessWidget {
  final LoyaltyProgram program;
  const ProgramCard({super.key, required this.program});

  Color get _color => _programColor(program);

  @override
  Widget build(BuildContext context) {
    final balance = LoyaltyService.balance(program.id);
    final checkout = LoyaltyService.lastCheckout(program.id);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: _color,
              child: Text(program.name.substring(0, 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(program.name, style: AppText.bodyStrong),
                Text(program.benefit, style: AppText.small),
              ]),
            ),
          ]),
          if (program.balanceKind != null) ...[
            const SizedBox(height: AppSpace.m),
            Container(
              padding: const EdgeInsets.all(AppSpace.m),
              decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: AppRadius.medium),
              child: balance == null
                  ? const Text('Noch nicht gescannt', style: AppText.small)
                  : Row(children: [
                      Expanded(
                        child: Text(
                          balance.valueCents != null ? '${euro(balance.valueCents!)} Guthaben' : counted(balance.points ?? 0, 'Punkt', 'Punkte'),
                          style: AppText.bodyStrong.copyWith(fontSize: 18),
                        ),
                      ),
                      Text('Stand ${_date(balance.at)}\n${balance.source}', textAlign: TextAlign.right, style: AppText.tiny),
                    ]),
            ),
          ],
          if (checkout != null) ...[
            const SizedBox(height: AppSpace.s),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                checkout.scanned ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                size: 18,
                color: checkout.scanned ? AppColors.primary : AppColors.warning,
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(_checkoutText(checkout), style: AppText.small)),
            ]),
          ],
          const SizedBox(height: AppSpace.m),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
                label: const Text('App öffnen'),
                onPressed: () => AppLinks.openProgramApp(program),
              ),
            ),
            if (program.balanceKind != null) ...[
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.document_scanner_outlined, size: 20),
                  label: const Text('Scannen'),
                  onPressed: () => scanBalanceFlow(context, program),
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }

  String _checkoutText(CheckoutRecord c) {
    final parts = <String>[];
    if (c.earnedCents != null) parts.add('+${euro(c.earnedCents!)} gesammelt');
    if (c.redeemedCents != null) parts.add('${euro(c.redeemedCents!)} eingelöst');
    if (c.points != null) parts.add(counted(c.points!, 'Punkt', 'Punkte'));
    if (c.scanned) {
      return 'Bon vom ${_date(c.date)}: an der Kasse gescannt${parts.isEmpty ? '' : ', ${parts.join(', ')}'}';
    }
    return 'Bon vom ${_date(c.date)}: keine ${program.name}-Zeile gefunden. App an der Kasse vergessen?';
  }
}

class _ScreenshotHelp extends StatelessWidget {
  const _ScreenshotHelp();

  @override
  Widget build(BuildContext context) {
    return const ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('So scannst du den Stand', style: AppText.bodyStrong),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Am einfachsten: Kassenbon einlesen, bei REWE den eBon aus der App (PDF). Steht dort eine Bonus- oder Punktezeile, '
            'übernimmt die App den Stand ohne weiteren Schritt.\n\n'
            'Ohne Bon: In der Händler-App einen Screenshot machen (iPhone: Seitentaste und Lauter-Taste), '
            'zurück in diese App, „Scannen“ tippen und den Screenshot wählen. Fertig.\n'
            'Kommst du gerade aus der Händler-App zurück, bietet die App den Scan von selbst an.\n'
            'Die Texterkennung läuft auf dem Gerät, das Bild wird nicht hochgeladen.',
            style: AppText.small,
          ),
        ),
      ],
    );
  }
}

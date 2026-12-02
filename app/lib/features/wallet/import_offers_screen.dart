// app/lib/features/wallet/import_offers_screen.dart
//
// Vorschau für Angebote, die der Übernehmen-Knopf von einer Händlerseite
// gelesen hat. Der Nutzer prüft, ordnet zu und übernimmt.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/expense_service.dart';
import '../../core/services/offer_import_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/wallet_service.dart';
import '../../core/widgets/product_picker_sheet.dart';
import '../../core/theme/app_theme.dart';

class ImportOffersScreen extends ConsumerStatefulWidget {
  final ImportBatch batch;

  const ImportOffersScreen({super.key, required this.batch});

  @override
  ConsumerState<ImportOffersScreen> createState() => _ImportOffersScreenState();
}

class _ImportOffersScreenState extends ConsumerState<ImportOffersScreen> {
  bool _saving = false;

  /// Bon zusätzlich als Ausgabe speichern (Schalter E7, Standard an).
  bool _asExpense = true;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    if (widget.batch.isReceipt) {
      ExpenseSettings.autoSave().then((v) {
        // Hat der Nutzer schon umgeschaltet, gilt seine Wahl
        if (mounted && !_touched) setState(() => _asExpense = v);
      });
    }
  }

  ImportBatch get batch => widget.batch;

  String _euro(int cents) => '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';
  String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';

  Future<void> _pick(ImportCandidate c) async {
    final chosen = await showProductPicker(
      context,
      c.title,
      emptyHint: 'Das Angebot wird nur angezeigt und fließt nicht in die Optimierung ein.',
    );
    if (chosen != null) {
      setState(() {
        c.product = chosen;
        c.selected = true;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    int count;
    String message;
    if (batch.isReceipt) {
      count = await OfferImportService.saveReceipt(batch);
      final parts = <String>[
        if (count > 0) '$count Bonpreise',
      ];
      if (_asExpense) {
        final purchase = PurchaseBuilder.fromReceipt(batch, owner: SupabaseService.currentUser?.id);
        await ref.read(expensesProvider.notifier).save(purchase);
        parts.add('Ausgabe ${euro(purchase.totalCents)}');
        count = count > 0 ? count : 1;
      }
      message = parts.isEmpty ? 'Nichts übernommen' : '${parts.join(' und ')} von ${batch.chain.displayName} gespeichert';
    } else {
      // Ersetzt frühere Übernahmen derselben Kette und Woche (korrigiert alte Fehler)
      final kept = await OfferImportService.saveOffers(batch);
      WalletService.setImportedOffers(kept);
      count = batch.candidates.where((c) => c.selected).length;
      message = '$count Angebote von ${batch.host} übernommen';
    }
    await OfferImportService.clearBuffered();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.pop(context, count);
  }

  @override
  Widget build(BuildContext context) {
    final selected = batch.candidates.where((c) => c.selected).length;
    final matched = batch.candidates.where((c) => c.product != null).length;
    final pricesOnly = batch.isReceipt && !batch.learnsPrices;
    final expense = batch.isReceipt ? PurchaseBuilder.fromReceipt(batch, owner: SupabaseService.currentUser?.id) : null;
    final canSave = (selected > 0 && !pricesOnly) || (batch.isReceipt && _asExpense);

    return PopScope(
      // Zurück = verwerfen: der gepufferte Bon kommt nicht wieder
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) OfferImportService.clearBuffered();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(batch.isReceipt ? 'Kassenbon übernehmen' : 'Angebote übernehmen')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${batch.chain.displayName} · ${batch.host}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(
                      batch.isReceipt
                          ? 'Einkauf vom ${_date(batch.validFrom)}${batch.validGuessed ? ' (kein Datum auf dem Bon gefunden, heute angenommen)' : ''}'
                          : 'Gültig ${_date(batch.validFrom)} – ${_date(batch.validTo)}'
                              '${batch.validGuessed ? ' (kein Datum auf der Seite gefunden, geschätzt)' : ''}',
                    ),
                    const SizedBox(height: 4),
                    if (pricesOnly)
                      Text(
                        'Für ${batch.chain.displayName} kennt die App noch keine Preise. Der Bon zählt nur als Ausgabe.',
                        style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      )
                    else
                      Text(
                        '${batch.candidates.length} erkannt, $matched dem Katalog zugeordnet. '
                        '${batch.isReceipt ? 'Zugeordnete Bonpreise ersetzen 60 Tage lang den Beispielpreis dieser Kette. ' : 'Nur zugeordnete Angebote fließen in die Optimierung ein. '
                            'Frühere Übernahmen von ${batch.chain.displayName} für diesen Zeitraum werden ersetzt. '}'
                        'Deine Zuordnungen merkt sich die App für das nächste Mal. '
                        '${batch.isReceipt ? 'Die Bonpreise bleiben auf diesem Gerät.' : 'Die Daten bleiben auf diesem Gerät.'}',
                        style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      ),
                  ],
                ),
              ),
            ),
            if (expense != null)
              Card(
                child: SwitchListTile(
                  key: const Key('as-expense'),
                  value: _asExpense,
                  onChanged: (v) {
                    setState(() {
                      _asExpense = v;
                      _touched = true;
                    });
                    ExpenseSettings.setAutoSave(v);
                  },
                  title: const Text('Als Ausgabe speichern'),
                  subtitle: Text(
                    'Endpreis ${euro(expense.totalCents)} · ${expense.lines.length} Zeilen. '
                    'Erscheint unter Profil → Ausgaben.',
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (batch.candidates.isEmpty && !pricesOnly)
              const ListTile(
                leading: Icon(Icons.search_off),
                title: Text('Keine Angebote erkannt'),
                subtitle: Text('Auf der Seite ganz nach unten scrollen und den Knopf erneut drücken.'),
              ),
            if (!pricesOnly)
              ...batch.candidates.map((c) => Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: CheckboxListTile(
                      value: c.selected,
                      onChanged: (v) => setState(() => c.selected = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_euro(c.priceCents)}'
                            '${c.originalPriceCents != null ? ' statt ${_euro(c.originalPriceCents!)}' : ''}'
                            '${c.unitInfo != null ? ' · ${c.unitInfo}' : ''}',
                          ),
                          if (!batch.isReceipt && c.warning(batch.chain) != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text('⚠ ${c.warning(batch.chain)}',
                                  style: const TextStyle(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w500)),
                            ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _pick(c),
                            child: Text(
                              c.product != null ? '→ ${c.product!.name} (ändern)' : '→ Kein Katalogprodukt – tippen zum Zuordnen',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: c.product != null ? AppColors.primaryDark : Colors.orange.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              icon: const Icon(Icons.download_done_rounded),
              label: Text(batch.isReceipt
                  ? (pricesOnly || selected == 0 ? 'Ausgabe speichern' : '$selected Bonpreise übernehmen')
                  : '$selected Angebote übernehmen'),
              onPressed: _saving || !canSave ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}

// app/lib/features/wallet/import_offers_screen.dart
//
// Vorschau für Angebote, die der Übernehmen-Knopf von einer Händlerseite
// gelesen hat. Der Nutzer prüft, ordnet zu und übernimmt.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/purchase.dart';
import '../../core/services/expense_service.dart';
import '../../core/services/expense_rights.dart';
import '../../core/services/household_service.dart';
import '../../core/services/participant_service.dart';
import '../expenses/split_screen.dart';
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

  /// Buch der Ausgabe: null = persönlich, sonst die Gruppe (nur mit Konto).
  String? _book;
  String? _paidBy;

  /// Aufteilung aus der Aufteilen-Seite (null = alle gleich).
  Purchase? _split;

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
        c.confirmed = true;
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
        if (count > 0) counted(count, 'Bonpreis', 'Bonpreise'),
      ];
      if (_asExpense) {
        await ref.read(expensesProvider.notifier).ready();
        var purchase = _inBook(PurchaseBuilder.fromReceipt(batch, owner: SupabaseService.currentUser?.id));
        final book = _book;
        if (book != null) {
          final parts = ref.read(participantsProvider(book)).value ?? const <Participant>[];
          final payer = _payer(parts);
          if (payer == null) {
            if (!mounted) return;
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Die Gruppe ist noch nicht geladen. Bitte kurz warten.')));
            return;
          }
          purchase = applySplit(
            _inBook(_split ?? purchase),
            participants: parts,
            paidBy: payer,
            weights: _split?.weights,
          );
        }
        await ref.read(expensesProvider.notifier).save(purchase);
        parts.add('Ausgabe ${euro(purchase.totalCents)}');
        count = count > 0 ? count : 1;
      }
      message = parts.isEmpty ? 'Nichts übernommen' : '${parts.join(' und ')} von $_shop gespeichert';
    } else {
      // Ersetzt frühere Übernahmen derselben Kette und Woche (korrigiert alte Fehler)
      final kept = await OfferImportService.saveOffers(batch);
      WalletService.setImportedOffers(kept);
      count = batch.candidates.where((c) => c.selected).length;
      message = '${counted(count, 'Angebot', 'Angebote')} von ${batch.host} übernommen';
    }
    await OfferImportService.clearBuffered();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.pop(context, count);
  }

  /// Der Bon im gewählten Buch, mit passender ID.
  Purchase _inBook(Purchase p) => p.copyWith(
        householdId: _book,
        id: PurchaseBuilder.idForBook(p.id, _book, ref.read(expensesProvider).all),
      );

  String get _shop => batch.receiptMerchant ?? batch.chain.displayName;

  Household? get _household {
    for (final h in ref.read(householdProvider).households) {
      if (h.id == _book) return h;
    }
    return null;
  }

  bool get _canChoosePayer => _household == null || ExpenseRights.canChoosePayer(_household!);

  /// Zahler: gewählt, sonst ich. Legen nur Admins den Zahler fest, bin ich es.
  String? _payer(List<Participant> parts) {
    if (_canChoosePayer && _paidBy != null && parts.any((p) => p.id == _paidBy && !p.isFormer)) return _paidBy;
    return parts.where((p) => p.isMe).firstOrNull?.id;
  }

  Future<void> _openSplit(Purchase base, List<Participant> parts) async {
    final payer = _payer(parts);
    if (payer == null) return;
    final draft = _split ?? _inBook(base);
    final result = await Navigator.push<Purchase>(
      context,
      MaterialPageRoute(builder: (_) => SplitScreen(purchase: draft, participants: parts, paidBy: payer, canChoosePayer: _canChoosePayer)),
    );
    if (result != null && mounted) {
      setState(() {
        _split = result;
        _paidBy = result.paidBy;
      });
    }
  }

  /// Karte „Persönlich oder Gruppe“, darunter Zahler und Aufteilung.
  Widget _bookCard(Purchase expense) {
    if (!SupabaseService.isSignedIn) {
      return const Card(
        child: ListTile(
          key: Key('split-needs-account'),
          leading: Icon(Icons.group_outlined),
          title: Text('In einer Gruppe aufteilen'),
          subtitle: Text('Mit Konto kannst du den Bon mit deiner Gruppe teilen: Positionen auf einzelne Personen ziehen oder auf mehrere verteilen.'),
        ),
      );
    }
    final households = ref.watch(householdProvider).households;
    if (households.isEmpty) return const SizedBox.shrink();
    final book = _book;
    final parts = book == null ? null : ref.watch(participantsProvider(book));
    final list = parts?.value ?? const <Participant>[];
    final payer = _payer(list);
    final payerName = list.where((p) => p.id == payer).firstOrNull?.name;
    final assigned = (_split?.lines ?? const <PurchaseLine>[]).where((l) => l.isAssigned).length;
    final shares = book == null || list.isEmpty || payer == null
        ? null
        : applySplit(_inBook(_split ?? expense), participants: list, paidBy: payer, weights: _split?.weights).shares;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Wessen Ausgabe?', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(
              key: const Key('book-personal'),
              label: const Text('Nur meine'),
              selected: book == null,
              onSelected: (_) => setState(() {
                _book = null;
                _split = null;
                _paidBy = null;
              }),
            ),
            for (final h in households)
              ChoiceChip(
                key: Key('book-${h.id}'),
                label: Text(h.name),
                selected: book == h.id,
                onSelected: (_) => setState(() {
                  _book = h.id;
                  _split = null;
                  _paidBy = null;
                }),
              ),
          ]),
          if (book != null) ...[
            const SizedBox(height: 8),
            if (parts == null || parts.isLoading)
              const LinearProgressIndicator()
            else if (parts.hasError)
              const Text('Gruppe konnte nicht geladen werden. Bitte Verbindung prüfen.', style: TextStyle(color: AppColors.danger))
            else ...[
              ListTile(
                key: const Key('open-split'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.call_split_rounded),
                title: Text('Bezahlt von ${payerName ?? '–'}'),
                subtitle: Text(
                  '${assigned == 0 ? 'Alles gemeinsam' : '$assigned ${assigned == 1 ? 'Position' : 'Positionen'} zugeordnet'}'
                  '${shares == null ? '' : ' · ${[for (final p in list) if ((shares[p.id] ?? 0) != 0) '${p.name} ${euro(shares[p.id]!)}'].join(', ')}'}',
                ),
                trailing: const Text('Aufteilen', style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
                onTap: () => _openSplit(expense, list),
              ),
            ],
          ],
        ]),
      ),
    );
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
                    Text('$_shop · ${batch.host}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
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
                        'Für $_shop kennt die App keine Preise. Der Bon zählt nur als Ausgabe.',
                        style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      )
                    else
                      Text(
                        '${batch.candidates.length} erkannt, $matched einem Produkt zugeordnet. '
                        '${batch.isReceipt ? 'Zugeordnete Bonpreise gelten 60 Tage lang für diese Kette, Rabattpreise nicht. ' : 'Nur zugeordnete Angebote fließen in die Optimierung ein. '
                            'Frühere Übernahmen von ${batch.chain.displayName} für diesen Zeitraum werden ersetzt. '}'
                        'Deine Zuordnungen merkt sich die App für das nächste Mal. '
                        '${batch.isReceipt ? 'Ohne Konto bleibt der Bon auf diesem Gerät, bis du dich anmeldest. '
                            'Mit Konto kommt die gespeicherte Ausgabe auf unseren Server. '
                            'Bonpreise teilst du nur, wenn du das im Profil einschaltest.' : 'Die Daten bleiben auf diesem Gerät.'}',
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
                    'Endpreis ${euro(expense.totalCents)} · ${counted(expense.lines.length, 'Zeile', 'Zeilen')}. '
                    'Erscheint im Tab Ausgaben.',
                  ),
                ),
              ),
            if (expense != null && _asExpense) _bookCard(expense),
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
                          if (batch.isReceipt && c.learnNote != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(c.learnNote!, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
                            ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _pick(c),
                            child: Text(
                              c.product != null ? '→ ${c.product!.name} (ändern)' : '→ Kein passendes Produkt, tippen zum Zuordnen',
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
                  ? (pricesOnly || selected == 0 ? 'Ausgabe speichern' : '${counted(selected, 'Bonpreis', 'Bonpreise')} übernehmen')
                  : '${counted(selected, 'Angebot', 'Angebote')} übernehmen'),
              onPressed: _saving || !canSave ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}

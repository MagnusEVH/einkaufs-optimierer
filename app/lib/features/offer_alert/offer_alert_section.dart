// app/lib/features/offer_alert/offer_alert_section.dart
//
// Angebotsmelder im Angebote-Tab: gemerkte Produkte mit den Angeboten in der
// Nähe ("Monster Energy · Energy Drink – 0,99 € bei REWE, EDEKA · bis Sa").
// Merken über [OfferWatchSearchScreen]: echte Treffer auswählen (Marke +
// Produkt), weil die Suche unscharf ist. Daten: marktguru, ohne Gewähr.

import 'package:flutter/material.dart';
import '../../core/services/offer_watch_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';

const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
String _date(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day}.${d.month}.';

/// "0,99 € bei REWE, EDEKA und trinkgut" (günstigster Preis, Ketten dazu).
String offerLine(List<OfferHit> offers) {
  if (offers.isEmpty) return '';
  final withPrice = offers.where((o) => o.priceCents != null).toList()
    ..sort((a, b) => a.priceCents!.compareTo(b.priceCents!));
  final best = withPrice.isEmpty ? null : withPrice.first.priceCents;
  final chains = <String>[];
  for (final o in (best == null ? offers : withPrice.where((o) => o.priceCents == best))) {
    if (!chains.contains(o.chainLabel)) chains.add(o.chainLabel);
  }
  final others = {for (final o in offers) o.chainLabel}.length - chains.length;
  final who = chains.length <= 1 ? chains.join() : '${chains.sublist(0, chains.length - 1).join(', ')} und ${chains.last}';
  return '${best == null ? '' : '${euro(best)} '}bei $who${others > 0 ? ' (+$others teurer)' : ''}';
}

/// "bis Sa 29.11." / "ab Mo 1.12."
String validityLine(List<OfferHit> offers, DateTime now) {
  final upcoming = offers.every((o) => o.isUpcoming(now));
  if (upcoming) {
    final from = offers.map((o) => o.validFrom!).reduce((a, b) => a.isBefore(b) ? a : b);
    return 'ab ${_date(from)}';
  }
  final ends = offers.where((o) => o.validTo != null).map((o) => o.validTo!).toList();
  if (ends.isEmpty) return '';
  final last = ends.reduce((a, b) => a.isAfter(b) ? a : b);
  return 'bis ${_date(last)}';
}

class OfferAlertSection extends StatefulWidget {
  final OfferWatchApi api;
  final DateTime Function() now;
  const OfferAlertSection({super.key, this.api = const OfferWatchApi(), this.now = DateTime.now});

  @override
  State<OfferAlertSection> createState() => _OfferAlertSectionState();
}

class _OfferAlertSectionState extends State<OfferAlertSection> {
  List<OfferWatch> _watches = const [];
  List<OfferHit> _hits = const [];
  List<OfferHit> _history = const [];
  bool _loading = false;
  String? _error;

  OfferWatchApi get api => widget.api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!api.available) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final watches = await api.watches();
      final hits = await api.hits();
      // Preisverlauf ist Zugabe: fehlt er, bleibt alles andere wie gehabt
      final history = await api.history().catchError((_) => const <OfferHit>[]);
      if (!mounted) return;
      setState(() {
        _watches = watches;
        _hits = hits;
        _history = history;
      });
      // Angesehen: beim nächsten Öffnen gilt nur Neues als neu
      if (watches.any((w) => _newFor(w))) await api.markSeen();
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<OfferHit> _hitsFor(OfferWatch w) => [for (final h in _hits) if (w.matches(h)) h];

  bool _newFor(OfferWatch w) => _hitsFor(w).any((h) => h.foundAt != null && h.foundAt!.isAfter(w.seenAt));

  Future<void> _add() async {
    final added = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => OfferWatchSearchScreen(api: api)));
    if (added == true) await _load();
  }

  Future<void> _remove(OfferWatch w) async {
    try {
      await api.remove(w.id);
      Telemetry.track('offer_watch_removed');
      await _load();
    } on AccountException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    return Container(
      key: const Key('offer_alert'),
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.large,
        border: Border.all(color: AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Row(children: [
          Icon(Icons.notifications_active_outlined, color: AppColors.primaryDark, size: 20),
          SizedBox(width: AppSpace.s),
          Text('Angebotsmelder', style: AppText.bodyStrong),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(
          api.available
              ? 'Merk dir Produkte. Hier steht, wenn eine Kette in deiner Nähe sie im Angebot hat.'
              : SupabaseService.isDemoMode
                  ? 'Braucht den Server, in dieser Version nicht verfügbar.'
                  : 'Mit Konto kannst du Produkte merken und siehst, wenn sie in deiner Nähe im Angebot sind.',
          style: AppText.small,
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.s),
          Text(_error!, style: AppText.small.copyWith(color: AppColors.danger)),
        ],
        if (_loading && _watches.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpace.l),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        for (final w in _watches) _watchTile(w, now),
        if (api.available) ...[
          const SizedBox(height: AppSpace.s),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('offer_watch_add'),
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Produkt merken'),
            ),
          ),
          const Text('Daten: marktguru, ohne Gewähr. Abgleich einmal am Tag.', style: AppText.tiny),
        ],
      ]),
    );
  }

  Widget _watchTile(OfferWatch w, DateTime now) {
    final hits = _hitsFor(w);
    final current = hits.where((h) => h.isCurrent(now)).toList();
    final upcoming = hits.where((h) => h.isUpcoming(now)).toList();
    final shown = current.isNotEmpty ? current : upcoming;
    final isNew = _newFor(w);
    final mixed = shown.any((h) => h.mixedVariants);
    final trend = PriceTrend.of([for (final h in _history) if (w.matches(h)) h], current, now);
    final low = trend.previousLow;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.m),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(w.label, style: AppText.body, key: Key('offer_watch_${w.id}'))),
              if (isNew) ...[
                const SizedBox(width: AppSpace.s),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: AppRadius.small),
                  child: const Text('neu', style: TextStyle(fontSize: 11, color: AppColors.primaryDark)),
                ),
              ],
            ]),
            const SizedBox(height: 2),
            if (shown.isEmpty)
              Text('Gerade kein Angebot in ${w.zip}', style: AppText.small)
            else ...[
              Text(
                '${offerLine(shown)} · ${validityLine(shown, now)}',
                style: AppText.small.copyWith(color: current.isNotEmpty ? AppColors.primaryDark : AppColors.inkMuted),
              ),
              if (mixed) const Text('Verschiedene Sorten, die genaue steht im Prospekt', style: AppText.tiny),
            ],
            // Preisverlauf: lohnt es sich wirklich?
            if (current.isNotEmpty && trend.isBestFor(now))
              Text(
                'So günstig wie seit ${trend.weeks(now)} Wochen nicht',
                key: Key('offer_best_${w.id}'),
                style: AppText.tiny.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w600),
              )
            else if (low != null)
              Text(
                'Tiefstpreis bisher: ${euro(low.priceCents!)} bei ${low.chainLabel}'
                '${low.validFrom != null ? ' (${low.validFrom!.day}.${low.validFrom!.month}.${low.validFrom!.year % 100})' : ''}',
                key: Key('offer_low_${w.id}'),
                style: AppText.tiny,
              ),
          ]),
        ),
        IconButton(
          tooltip: 'Nicht mehr melden',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close, size: 18, color: AppColors.inkSubtle),
          onPressed: () => _remove(w),
        ),
      ]),
    );
  }
}

/// Produkt suchen und merken. Zeigt echte Angebote, gruppiert nach Marke +
/// Produkt. Ist gerade nichts im Angebot, kann man die Marke als Ganzes merken.
class OfferWatchSearchScreen extends StatefulWidget {
  final OfferWatchApi api;
  final String initialQuery;
  const OfferWatchSearchScreen({super.key, this.api = const OfferWatchApi(), this.initialQuery = ''});

  @override
  State<OfferWatchSearchScreen> createState() => _OfferWatchSearchScreenState();
}

class _OfferWatchSearchScreenState extends State<OfferWatchSearchScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  final _zip = TextEditingController();
  List<OfferGroup>? _groups;
  String _searched = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Telemetry.screen('angebotsmelder_suche');
    widget.api.savedZip().then((z) {
      if (z != null && mounted && _zip.text.isEmpty) setState(() => _zip.text = z);
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _zip.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    final zip = _zip.text.trim();
    if (!RegExp(r'^\d{5}$').hasMatch(zip)) return setState(() => _error = 'Bitte deine PLZ eingeben (5 Ziffern).');
    if (q.length < 2) return setState(() => _error = 'Bitte mindestens 2 Buchstaben eingeben.');
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.saveZip(zip);
      final groups = await widget.api.search(q, zip);
      Telemetry.track('offer_search', props: {'groups': groups.length});
      if (mounted) {
        setState(() {
          _groups = groups;
          _searched = q;
        });
      }
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _watch(String brand, String product) async {
    setState(() => _busy = true);
    try {
      await widget.api.add(brand, product, _zip.text.trim());
      Telemetry.track('offer_watch_added', props: {'any': product == '*'});
      if (mounted) Navigator.pop(context, true);
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    return Scaffold(
      appBar: AppBar(title: const Text('Produkt merken')),
      body: ListView(padding: const EdgeInsets.all(AppSpace.l), children: [
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('offer_query'),
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(labelText: 'Produkt oder Marke', hintText: 'z. B. Monster'),
              onSubmitted: (_) => _search(),
            ),
          ),
          const SizedBox(width: AppSpace.m),
          SizedBox(
            width: 96,
            child: TextField(
              key: const Key('offer_zip'),
              controller: _zip,
              keyboardType: TextInputType.number,
              maxLength: 5,
              autofillHints: const [AutofillHints.postalCode],
              decoration: const InputDecoration(labelText: 'PLZ', counterText: ''),
              onSubmitted: (_) => _search(),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.m),
        FilledButton(
          key: const Key('offer_search'),
          onPressed: _busy ? null : _search,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Angebote suchen'),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.m),
          Text(_error!, style: AppText.small.copyWith(color: AppColors.danger)),
        ],
        if (groups != null) ...[
          const SizedBox(height: AppSpace.l),
          Text(
            groups.isEmpty
                ? 'Gerade kein Angebot zu „$_searched“ in deiner Nähe.'
                : 'Tippe an, was du meinst. Gemeldet wird nur genau das.',
            style: AppText.small,
          ),
          for (final g in groups)
            Card(
              child: ListTile(
                key: Key('offer_group_${g.brand}_${g.product}'),
                title: Text('${g.brand} · ${g.product}'),
                subtitle: Text([
                  offerLine(g.offers),
                  validityLine(g.offers, DateTime.now()),
                  if (g.offers.any((o) => o.mixedVariants)) 'versch. Sorten',
                ].where((s) => s.isNotEmpty).join(' · ')),
                trailing: const Icon(Icons.notifications_none),
                onTap: _busy ? null : () => _watch(g.brand, g.product),
              ),
            ),
          const SizedBox(height: AppSpace.m),
          OutlinedButton(
            key: const Key('offer_watch_any'),
            onPressed: _busy ? null : () => _watch(_searched, '*'),
            child: Text('Alles merken, dessen Marke „$_searched“ enthält'),
          ),
          const SizedBox(height: AppSpace.xs),
          const Text(
            'Gut, wenn es gerade nicht im Angebot ist. Die Sorte steht in Angeboten meist nicht dabei.',
            style: AppText.tiny,
          ),
        ],
      ]),
    );
  }
}

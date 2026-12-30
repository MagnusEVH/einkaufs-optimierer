// app/lib/features/stores_map/where_to_buy_screen.dart
//
// „Wo gibt es …?“: Produkt eingeben, Läden in der Nähe (oder auf dem Weg zur
// Arbeit) sehen. Gemeldet („Gibt's hier“) vor vermutlich (Ladentyp passt) vor
// vielleicht. Für Ketten zusätzlich die gemerkten Angebote aus dem
// Angebotsmelder. Antippen eines Ladens zeigt ihn auf der Karte.

import 'package:flutter/material.dart';

import '../../core/models/store.dart';
import '../../core/services/grundartikel.dart';
import '../../core/services/location_service.dart';
import '../../core/services/my_places_service.dart';
import '../../core/services/offer_watch_service.dart';
import '../../core/services/specialty_items.dart';
import '../../core/services/store_directory.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';
import '../../core/services/where_to_buy.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/named_field.dart';
import 'chain_style.dart';

class WhereToBuyScreen extends StatefulWidget {
  const WhereToBuyScreen({
    super.key,
    required this.from,
    this.initialQuery = '',
    this.api = const ProductReportApi(),
    this.offerApi = const OfferWatchApi(),
  });

  /// Standort für Entfernungen.
  final UserLocation from;
  final String initialQuery;
  final ProductReportApi api;
  final OfferWatchApi offerApi;

  @override
  State<WhereToBuyScreen> createState() => _WhereToBuyScreenState();
}

class _WhereToBuyScreenState extends State<WhereToBuyScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  String _searched = '';
  bool _byRoute = false;
  bool _loading = false;
  String? _note;
  List<ProductReport> _reports = const [];
  List<OfferHit> _offers = const [];

  @override
  void initState() {
    super.initState();
    Telemetry.screen('wo_gibt_es');
    // Läden kommen kachelweise: Umkreis und ggf. Arbeitsweg laden, dann neu zeichnen.
    StoreDirectory.revision.addListener(_onStoresChanged);
    StoreDirectory.ensureAround(widget.from.latitude, widget.from.longitude, 30);
    final home = MyPlacesService.home, work = MyPlacesService.work;
    if (home != null && work != null) {
      StoreDirectory.ensureBetween(
          home.location.latitude, home.location.longitude, work.location.latitude, work.location.longitude, 10);
    }
    if (widget.initialQuery.trim().length >= 2) {
      // _search nutzt FocusScope (geerbtes Widget) → erst nach dem ersten Bild
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search(widget.initialQuery);
      });
    }
  }

  void _onStoresChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    StoreDirectory.revision.removeListener(_onStoresChanged);
    _query.dispose();
    super.dispose();
  }

  Future<void> _search(String raw) async {
    final q = canonicalProduct(raw);
    if (q.length < 2) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _query.text = q;
      _searched = q;
      _loading = true;
      _note = null;
      _reports = const [];
      _offers = const [];
    });
    var reports = const <ProductReport>[];
    var offers = const <OfferHit>[];
    String? note;
    if (widget.api.available) {
      try {
        reports = await widget.api.forProduct(q);
      } on AccountException catch (e) {
        note = e.message;
      }
      try {
        final low = q.toLowerCase();
        offers = [
          for (final h in await widget.offerApi.hits())
            if (h.brand.toLowerCase().contains(low) || h.product.toLowerCase().contains(low)) h,
        ];
      } on AccountException {
        // Angebotsmelder ist Zusatz; ohne ihn geht die Suche trotzdem
      }
    } else {
      note = 'Meldungen anderer („Gibt\'s hier“) siehst du mit Konto.';
    }
    if (!mounted || _searched != q) return;
    setState(() {
      _reports = reports;
      _offers = offers;
      _note = note;
      _loading = false;
    });
  }

  List<String> get _suggestions {
    final q = _query.text;
    if (q.trim().length < 2 || q == _searched) return const [];
    return {
      for (final s in SpecialtyItem.search(q, limit: 5)) s.name,
      for (final g in Grundartikel.search(q, limit: 3)) g.name,
    }.take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    final home = MyPlacesService.home, work = MyPlacesService.work;
    final canRoute = home != null && work != null;
    final results = _searched.isEmpty
        ? const <WhereResult>[]
        : rankWhereToBuy(
            query: _searched,
            stores: StoreDirectory.all,
            reports: _reports,
            from: widget.from,
            home: home?.location,
            work: work?.location,
            byRoute: _byRoute && canRoute,
          );
    final item = _searched.isEmpty ? null : SpecialtyItem.find(_searched);
    final everyday = _searched.isNotEmpty && item == null && Grundartikel.find(_searched) != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Wo gibt es …?')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xl),
        children: [
          NamedField(name: 'Produkt suchen', child: TextField(
            controller: _query,
            autofocus: widget.initialQuery.isEmpty,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hint: const QuietHint('z. B. Kimchi, Pelmeni, Sucuk, Tempeh'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: 'Suchen',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => _search(_query.text),
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: _search,
          )),
          if (_suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s),
              child: Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
                for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => _search(s)),
              ]),
            ),
          if (canRoute && _searched.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.m),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('In der Nähe'), icon: Icon(Icons.near_me_outlined)),
                  ButtonSegment(value: true, label: Text('Auf dem Weg zur Arbeit'), icon: Icon(Icons.work_outline_rounded)),
                ],
                selected: {_byRoute},
                onSelectionChanged: (s) => setState(() => _byRoute = s.first),
              ),
            ),
          const SizedBox(height: AppSpace.m),
          if (_loading) const LinearProgressIndicator(),
          if (item != null)
            Text('${item.icon} ${item.name}: ${item.kueche.label}. '
                'Vermutet wird nach Ladentyp, ohne Sortimentsdaten.', style: AppText.small),
          if (everyday)
            const Text('Alltagsartikel: Den gibt es in fast jedem Supermarkt. '
                'Unten stehen nur Läden, für die jemand „Gibt\'s hier“ gemeldet hat.', style: AppText.small),
          if (_note != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(_note!, style: AppText.small)),
          if (_offers.isNotEmpty) ...[
            const _Header('Bei Ketten im Angebot (Angebotsmelder)'),
            for (final o in _offers.take(5))
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.local_offer_outlined, color: AppColors.primary),
                title: Text('${o.brand} ${o.product}'),
                subtitle: Text('${o.chainLabel}${o.validTo != null ? ' · bis ${o.validTo!.day}.${o.validTo!.month}.' : ''}'),
                trailing: o.priceCents != null ? Text(euro(o.priceCents!), style: AppText.bodyStrong) : null,
              ),
          ],
          if (_searched.isNotEmpty && !_loading && results.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.l),
              child: Text(
                item == null && !everyday
                    ? 'Dazu gibt es noch keine Meldung in der Nähe. Wenn du es in einem Laden siehst: '
                        'Laden auf der Karte antippen → „Gibt\'s hier melden“.'
                    : 'In 50 km Umkreis kein passender Laden und keine Meldung.',
                style: AppText.body,
              ),
            ),
          ..._sections(results),
          if (_searched.isNotEmpty && results.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.l),
              child: Text('Gesehen? Laden auf der Karte antippen → „Gibt\'s hier melden“. So wissen es alle.', style: AppText.small),
            ),
        ],
      ),
    );
  }

  Iterable<Widget> _sections(List<WhereResult> results) sync* {
    final now = DateTime.now();
    WhereKind? last;
    for (final r in results) {
      if (r.kind != last) {
        last = r.kind;
        yield _Header(switch (r.kind) {
          WhereKind.reported => "Gemeldet: Gibt's hier",
          WhereKind.likely => 'Vermutlich',
          WhereKind.maybe => 'Vielleicht',
        });
      }
      yield _ResultTile(result: r, now: now, onTap: () => Navigator.pop(context, r.store));
    }
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.l, bottom: AppSpace.xs),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.inkSubtle)),
      );
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.now, required this.onTap});
  final WhereResult result;
  final DateTime now;
  final VoidCallback onTap;

  String get _why {
    final s = result.store;
    final r = result.report;
    if (r != null) {
      return [
        'Gemeldet ${formatAgo(r.lastReported, now)}',
        if (r.lastPriceCents != null) euro(r.lastPriceCents!),
        if (r.reports > 1) '${r.reports} Meldungen',
        if (r.mine) 'auch von dir',
      ].join(' · ');
    }
    final type = switch (s.chain) {
      SupermarketChain.asia => 'Asia-Laden',
      SupermarketChain.international => 'Internationaler Laden',
      SupermarketChain.bio => 'Bioladen',
      _ => s.chain.displayName,
    };
    return result.kind == WhereKind.likely ? '$type, Sortiment passt vermutlich' : '$type, vielleicht';
  }

  @override
  Widget build(BuildContext context) {
    final s = result.store;
    final faded = result.report?.isFaded(now) ?? false;
    final metric = result.detourMeters != null ? '+${formatMeters(result.detourMeters!)} Umweg' : formatMeters(result.distanceMeters);
    return Opacity(
      opacity: faded ? 0.5 : 1,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: chainColorFor(s.chain).withValues(alpha: 0.12),
          child: Icon(chainIconFor(s.chain), color: chainColorFor(s.chain), size: 20),
        ),
        title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${s.city ?? s.district ?? ''}${(s.city ?? s.district) != null ? ' · ' : ''}$_why'
            '${faded ? ' · lange her' : ''}'),
        trailing: Text(metric, style: AppText.small),
      ),
    );
  }
}

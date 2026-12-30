// app/lib/features/offer_alert/chain_offers_section.dart
//
// "Prospekte" im Angebote-Tab: alle aktuellen Angebote ganzer Ketten
// (ALDI SÜD, mit Key auch ALDI Nord, Penny, Netto Nord, Denns) aus der
// PrijsProfeet-API und weitere aus der eigenen Prospekt-Pipeline. Nur mit Konto; ohne Daten bleibt der Abschnitt weg.
// Pflicht laut PrijsProfeet: sichtbarer Link, wo deren Daten erscheinen.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/chain_offer_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/named_field.dart';

const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
String _date(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day}.${d.month}.';

/// "bis Sa 27.12." / "ab Mo 28.12."
String chainOfferValidity(ChainOffer o, DateTime now) {
  if (o.isUpcoming(now)) return 'ab ${_date(o.validFrom!)}';
  if (o.validUntil != null) return 'bis ${_date(o.validUntil!)}';
  return '';
}

class ChainOffersSection extends StatefulWidget {
  final ChainOfferApi api;
  final DateTime Function() now;
  const ChainOffersSection({super.key, this.api = const ChainOfferApi(), this.now = DateTime.now});

  @override
  State<ChainOffersSection> createState() => _ChainOffersSectionState();
}

class _ChainOffersSectionState extends State<ChainOffersSection> {
  static const _pageSize = 20;
  List<ChainOffer> _all = const [];
  String? _retailer;
  String _query = '';
  int _shown = _pageSize;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.api.available) return;
    final offers = await widget.api.loadAll();
    if (mounted) setState(() => _all = offers);
  }

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final active = visibleChainOffers(_all, now);
    if (active.isEmpty) return const SizedBox.shrink();
    final retailers = <String>{for (final o in active) o.retailer}.toList()..sort();
    final read = {for (final o in active) if (o.source == ChainOfferSource.leaflet) o.retailerLabel}.toList()..sort();
    final list = visibleChainOffers(_all, now, retailer: _retailer, query: _query);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.l),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.l),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.large,
          border: Border.all(color: AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Prospekte', style: AppText.title.copyWith(fontSize: 17))),
            Text(counted(active.length, 'Angebot', 'Angebote'), style: AppText.small.copyWith(fontFeatures: AppText.tab)),
          ]),
          // Pflicht-Namensnennung (Bedingung der PrijsProfeet-API)
          if (active.any((o) => o.source == ChainOfferSource.prijsprofeet))
            _source('chain_offers_attribution', ChainOffer.attributionText, ChainOffer.attributionUrl),
          if (read.isNotEmpty) _source('leaflet_offers_attribution', '${read.join(', ')}: ${ChainOffer.leafletText}', null),
          if (retailers.length > 1)
            Wrap(spacing: AppSpace.s, children: [
              ChoiceChip(
                label: const Text('Alle'),
                selected: _retailer == null,
                onSelected: (_) => setState(() {
                  _retailer = null;
                  _shown = _pageSize;
                }),
              ),
              for (final r in retailers)
                ChoiceChip(
                  key: Key('chain_chip_$r'),
                  label: Text(chainOfferRetailerLabel(r)),
                  selected: _retailer == r,
                  onSelected: (_) => setState(() {
                    _retailer = r;
                    _shown = _pageSize;
                  }),
                ),
            ]),
          const SizedBox(height: AppSpace.s),
          NamedField(name: 'Im Prospekt suchen', child: TextField(
            key: const Key('chain_offers_search'),
            decoration: const InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search, size: 20),
              hint: QuietHint('Im Prospekt suchen, z. B. Kaffee'),
            ),
            onChanged: (v) => setState(() {
              _query = v;
              _shown = _pageSize;
            }),
          )),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.m),
              child: Text('Nichts gefunden.', style: AppText.small),
            ),
          for (final o in list.take(_shown)) _tile(o, now),
          if (list.length > _shown)
            TextButton(
              onPressed: () => setState(() => _shown += 50),
              child: Text('Mehr zeigen (${list.length - _shown} weitere)'),
            ),
        ]),
      ),
    );
  }

  Widget _source(String key, String text, String? url) => InkWell(
        key: Key(key),
        onTap: url == null ? null : () => _open(url),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Text(
            '$text · ohne Gewähr, maßgeblich ist der Markt',
            style: url == null ? AppText.tiny : AppText.tiny.copyWith(decoration: TextDecoration.underline),
          ),
        ),
      );

  Widget _tile(ChainOffer o, DateTime now) {
    final sub = [
      o.retailerLabel,
      if (o.brand != null) o.brand!,
      if (o.quantity != null) o.quantity!,
      if (o.unitPriceCents != null && o.unit != null) '${euro(o.unitPriceCents!)}/${o.unit}',
      if (o.unitPriceText != null) o.unitPriceText!,
    ].join(' · ');
    final validity = chainOfferValidity(o, now);
    return InkWell(
      key: Key('chain_offer_${o.id}'),
      onTap: o.productUrl == null ? null : () => _open(o.productUrl!),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpace.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.name, style: AppText.body),
              Text(sub, style: AppText.small),
              if (o.note != null) Text(o.note!, style: AppText.tiny, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (validity.isNotEmpty)
                Text(validity, style: AppText.tiny.copyWith(color: o.isCurrent(now) ? AppColors.primaryDark : AppColors.inkSubtle)),
            ]),
          ),
          const SizedBox(width: AppSpace.s),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (o.priceCents != null)
              Text(euro(o.priceCents!), style: AppText.bodyStrong.copyWith(fontFeatures: AppText.tab)),
            if (o.appPriceCents != null)
              Text(
                '${euro(o.appPriceCents!)} mit App',
                style: o.priceCents == null
                    ? AppText.bodyStrong.copyWith(fontFeatures: AppText.tab)
                    : AppText.tiny.copyWith(fontFeatures: AppText.tab),
              ),
            if (o.originalPriceCents != null && o.originalPriceCents! > o.sortCents)
              Text(
                euro(o.originalPriceCents!),
                style: AppText.tiny.copyWith(decoration: TextDecoration.lineThrough, fontFeatures: AppText.tab),
              ),
          ]),
        ]),
      ),
    );
  }
}

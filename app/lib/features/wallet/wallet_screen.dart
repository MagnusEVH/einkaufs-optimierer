// app/lib/features/wallet/wallet_screen.dart
//
// Angebote & Vorteile: oben „Deine Karten“ (Händler-Apps aus my_apps als
// Karten-Leiste), darunter Angebotsmelder, Wochenrunde, Coupons und Angebote.

import 'package:flutter/material.dart';
import '../my_apps/my_apps_screen.dart';
import '../../core/models/loyalty_wallet.dart';
import '../../core/models/store.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/german_number.dart';
import '../../core/services/wallet_service.dart';
import 'weekly_round_card.dart';
import 'receipt_inbox_card.dart';
import '../../core/theme/app_theme.dart';
import '../offer_alert/offer_alert_section.dart';
import '../offer_alert/chain_offers_section.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  List<UserCoupon> _coupons = [];
  List<WeeklyOffer> _offers = [];
  int _expiredCount = 0;

  @override
  void initState() {
    super.initState();
    WalletService.offersRevision.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    WalletService.offersRevision.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    await WalletService.loadScrapedOffers();
    final offers = WalletService.weeklyOffers;
    final now = DateTime.now();
    // Scheinangebote (schon in den letzten 30 Tagen so günstig) ans Ende
    final valid = WeeklyOffer.realDealsFirst(offers.where((o) => o.isValidAt(now)));
    if (mounted) {
      setState(() {
        _coupons = WalletService.coupons;
        _offers = valid;
        _expiredCount = offers.length - valid.length;
      });
    }
  }

  void _showAddCouponDialog() {
    SupermarketChain selectedChain = SupermarketChain.rewe;
    final titleController = TextEditingController();
    final valueController = TextEditingController(text: '10');
    String? valueError;
    String? minSpendError;
    final minSpendController = TextEditingController(text: '0');
    String discountType = 'percent';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Coupon manuell hinzufügen', style: AppText.title),
              const SizedBox(height: 16),
              DropdownButtonFormField<SupermarketChain>(
                value: selectedChain,
                decoration: const InputDecoration(labelText: 'Supermarkt-Kette', border: OutlineInputBorder()),
                items: SupermarketChain.pricedChains.map((c) => DropdownMenuItem(value: c, child: Text(c.displayName))).toList(),
                onChanged: (val) {
                  if (val != null) setModalState(() => selectedChain = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Coupon-Titel (z. B. 15% auf Molkereiprodukte)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: discountType,
                      decoration: const InputDecoration(labelText: 'Rabatt-Art', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'percent', child: Text('Prozent (%)')),
                        DropdownMenuItem(value: 'fixed_amount', child: Text('Betrag (€)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => discountType = val);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: valueController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: discountType == 'percent' ? 'Rabatt in %' : 'Rabatt in €',
                        errorText: valueError,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: minSpendController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Mindesteinkaufswert in Euro (optional, 0 = kein)',
                  border: const OutlineInputBorder(),
                  errorText: minSpendError,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                  onPressed: () {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;
                    final percent = discountType == 'percent';
                    final val = parseGermanNumber(valueController.text)?.toDouble();
                    final minText = minSpendController.text.trim();
                    final minSpendEuro = minText.isEmpty ? 0.0 : parseGermanNumber(minText);
                    setModalState(() {
                      valueError = val == null || val <= 0 || (percent && val > 100) ? 'Bitte prüfen' : null;
                      minSpendError = minSpendEuro == null || minSpendEuro < 0 ? 'Bitte prüfen' : null;
                    });
                    if (valueError != null || minSpendError != null) return;

                    WalletService.addCoupon(UserCoupon(
                      id: 'coup-${DateTime.now().millisecondsSinceEpoch}',
                      chain: selectedChain,
                      title: title,
                      discountType: discountType,
                      // Beträge liegen in Cent, Prozente wie eingegeben
                      discountValue: percent ? val! : (val! * 100).roundToDouble(),
                      minSpendCents: (minSpendEuro! * 100).round(),
                      isActive: true,
                    ));

                    Navigator.pop(ctx);
                    _refresh();
                  },
                  child: const Text('Coupon speichern', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCoupons = _coupons.where((c) => c.isActive).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Angebote & Vorteile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_card_outlined),
            tooltip: 'Coupon hinzufügen',
            onPressed: _showAddCouponDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Deine Karten: Händler-Apps für die Kasse, Guthaben auf einen Blick
          const LoyaltyStrip(),
          const SizedBox(height: AppSpace.xl),
          // Angebotsmelder: gemerkte Produkte und Angebote in der Nähe
          const OfferAlertSection(),
          const SizedBox(height: AppSpace.l),
          // Prospekte ganzer Ketten (PrijsProfeet, eigene Pipeline), nur mit Konto und Daten
          const ChainOffersSection(),
          // Überblick: nur Zahlen, ruhige Fläche
          Container(
            padding: const EdgeInsets.all(AppSpace.xxl),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.large,
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Aktive Angebote', style: AppText.small),
                const SizedBox(height: AppSpace.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(counted(activeCoupons, 'Coupon', 'Coupons'), style: AppText.figure),
                    const SizedBox(width: AppSpace.s),
                    Flexible(
                      child: Text('und ${counted(_offers.length, 'Wochenangebot', 'Wochenangebote')}',
                          style: AppText.small.copyWith(fontFeatures: AppText.tab)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.l),
          const WeeklyRoundCard(),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined, color: AppColors.inkMuted),
              title: const Text('Kassenbon einlesen', style: AppText.bodyStrong),
              subtitle: const Text('Papierbon fotografieren oder eBon aus der REWE-App (PDF) wählen: echte Preise deiner Filiale. Das Foto bleibt auf dem Gerät.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => launchUrl(Uri.base.resolve('bon.html'), webOnlyWindowName: '_self'),
            ),
          ),
          // eBons per Mail-Weiterleitung (nur mit Konto und eingerichtetem Postfach)
          const ReceiptInboxCard(),
          const SizedBox(height: 20),

          // ── Active Coupons ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.local_offer_outlined, size: 20, color: AppColors.inkMuted),
              const SizedBox(width: 8),
              Expanded(child: Text('Aktive Coupons ($activeCoupons)', style: AppText.title.copyWith(fontSize: 17))),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Coupon'),
                onPressed: _showAddCouponDialog,
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Manuell hinzugefügt oder über „Deine Karten“ importiert.',
            style: TextStyle(fontSize: 12, color: AppColors.inkSubtle),
          ),
          const SizedBox(height: 10),

          ..._coupons.map((coup) {
            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.medium,
                side: const BorderSide(color: AppColors.line),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.surfaceAlt,
                  child: Text(
                    coup.discountType == 'percent' ? '${coup.discountValue.toInt()} %' : '€',
                    style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w500, fontSize: 13, fontFeatures: AppText.tab),
                  ),
                ),
                title: Text(coup.title, style: AppText.bodyStrong),
                subtitle: Text(
                  '${coup.chain.displayName}${coup.minSpendCents > 0 ? " · ab ${euro(coup.minSpendCents)}" : ""}',
                ),
                trailing: Switch(
                  value: coup.isActive,
                  activeColor: AppColors.primary,
                  onChanged: (_) {
                    WalletService.toggleCoupon(coup.id);
                    _refresh();
                  },
                ),
              ),
            );
          }),
          const SizedBox(height: 24),

          // ── Weekly Promotional Offers ──
          Row(
            children: [
              const Icon(Icons.campaign_outlined, size: 20, color: AppColors.inkMuted),
              const SizedBox(width: 8),
              Text('Wöchentliche Angebote', style: AppText.title.copyWith(fontSize: 17)),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Beispiele und Angebote, die du übernommen hast. Abgelaufene zählen nicht.',
            style: TextStyle(fontSize: 12, color: AppColors.inkSubtle),
          ),
          if (_expiredCount > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${counted(_expiredCount, 'abgelaufenes Angebot', 'abgelaufene Angebote')} ausgeblendet',
              style: const TextStyle(fontSize: 12, color: AppColors.inkSubtle),
            ),
          ],
          const SizedBox(height: 10),
          if (_offers.isEmpty)
            Card(
              elevation: 0,
              color: AppColors.surfaceAlt,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.medium),
              child: const ListTile(
                leading: Icon(Icons.event_busy_outlined),
                title: Text('Zurzeit keine gültigen Angebote'),
                subtitle: Text('Übernimm Angebote über die Wochenrunde weiter oben.'),
              ),
            ),

          ..._offers.map((off) {
            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.medium,
                side: const BorderSide(color: AppColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.s),
                    leading: OfferBadge(off),
                    title: Text(off.productName, style: AppText.bodyStrong),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          '${off.chain.displayName} · ${off.unitInfo ?? off.title}',
                          style: AppText.small,
                        ),
                        Text(
                          off.source ?? 'Beispieldaten',
                          style: AppText.tiny,
                        ),
                        const SizedBox(height: AppSpace.xs),
                        // Umbruch statt Zeile: Neben dem Preis ist auf kleinen Handys kein Platz für beides
                        Wrap(
                          spacing: AppSpace.s,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.event_outlined,
                                  size: 14,
                                  color: off.isExpired ? AppColors.danger : AppColors.inkSubtle,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    off.displayValidity,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: off.isExpired ? AppColors.danger : AppColors.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (off.daysRemaining != null && off.daysRemaining! <= 3 && !off.isExpired)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.warningSoft,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  off.daysRemaining == 0 ? 'Heute letztmals' : 'Noch ${counted(off.daysRemaining!, 'Tag', 'Tage')}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.warning,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          euro((off.discountPriceEuros * 100).round()),
                          style: AppText.price,
                        ),
                        Text(
                          'statt ${euro((off.regularPriceEuros * 100).round())}',
                          style: AppText.tiny.copyWith(fontFeatures: AppText.tab, decoration: TextDecoration.lineThrough),
                        ),
                      ],
                    ),
                  ),
                  // Scheinangebot: vor Kurzem schon so günstig (Pflichtangabe des Händlers).
                  // Über die ganze Breite, neben dem Preis ist kein Platz für den Satz.
                  if (off.notReallyCheaper)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.m),
                      child: Text(
                        'Tiefstpreis in 30 Tagen: ${euro(off.lowest30Cents!)}',
                        key: Key('offer_low30_${off.id}'),
                        style: AppText.tiny.copyWith(fontFeatures: AppText.tab, color: AppColors.warning),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Rabatt-Plakette eines Wochenangebots: Rabatt ehrlich gegen den
/// 30-Tage-Tiefstpreis gerechnet; ein Scheinangebot bekommt keine Prozente.
class OfferBadge extends StatelessWidget {
  final WeeklyOffer offer;
  const OfferBadge(this.offer, {super.key});

  @override
  Widget build(BuildContext context) {
    final fake = offer.notReallyCheaper;
    return Container(
      key: Key('offer_badge_${offer.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: fake ? AppColors.warningSoft : AppColors.surfaceAlt,
        borderRadius: AppRadius.small,
      ),
      child: Text(
        fake ? 'war schon\nso günstig' : '−${offer.honestDiscountPercent} %',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: fake ? AppColors.warning : AppColors.ink,
          fontWeight: FontWeight.w500,
          fontSize: fake ? 10 : 12,
          height: fake ? 1.1 : null,
          fontFeatures: AppText.tab,
        ),
      ),
    );
  }
}

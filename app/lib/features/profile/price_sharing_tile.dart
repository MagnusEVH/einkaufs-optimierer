// app/lib/features/profile/price_sharing_tile.dart
//
// Schalter "Bonpreise mit anderen teilen" (Profil → Datenschutz). Nur mit Konto
// und erreichbarem Server sichtbar. Aus löscht auf dem Server alles Eigene.

import 'package:flutter/material.dart';
import '../../core/services/community_price_service.dart';
import '../../core/theme/app_theme.dart';

class PriceSharingTile extends StatefulWidget {
  const PriceSharingTile({super.key});

  @override
  State<PriceSharingTile> createState() => _PriceSharingTileState();
}

class _PriceSharingTileState extends State<PriceSharingTile> {
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    CommunityPriceService.sharingEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    final ok = await CommunityPriceService.setSharing(on);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _on = on;
    });
    final text = !ok
        ? 'Das hat nicht geklappt. Bitte später noch einmal.'
        : on
            ? 'Danke! Deine Bonpreise helfen ab dem nächsten Bon.'
            : 'Ausgeschaltet. Deine geteilten Preise sind gelöscht.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    if (ok && on) await CommunityPriceService.load();
  }

  @override
  Widget build(BuildContext context) {
    if (_on == null) return const SizedBox.shrink();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile.adaptive(
        key: const Key('price_sharing_toggle'),
        secondary: const Icon(Icons.groups_outlined, color: AppColors.inkMuted),
        value: _on!,
        onChanged: _busy ? null : _set,
        title: const Text('Bonpreise mit anderen teilen'),
        subtitle: const Text(
          'Preise von deinen Kassenbons (Artikel, Kette, Tag, grobe Region) fließen '
          'ohne deinen Namen in einen mittleren Preis ein. Ohne Laden, ohne Uhrzeit, erst ab 2 Konten '
          'sichtbar, nach 90 Tagen gelöscht. Ausschalten löscht alles.',
        ),
      ),
      const Divider(),
    ]);
  }
}

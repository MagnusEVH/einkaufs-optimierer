// app/lib/features/profile/legal_screen.dart
//
// Rechtliches & Lizenzen: Namensnennungen der Datenquellen. Auf der Karte
// steht nur ein kleines ⓘ (beim Öffnen kurz aufgeklappt); hier alles
// vollständig. Impressum und Datenschutzerklärung folgen mit Phase 5.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../stores_map/map_tile_style.dart';

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  static const _sources = <(String, String, String)>[
    ('Ladenliste und Karte', 'Daten © OpenStreetMap-Mitwirkende, verfügbar unter der Open Database License (ODbL 1.0).',
        'https://www.openstreetmap.org/copyright'),
    ('Kartenstil „Standard“', 'Kartenkacheln © CARTO, Kartendaten © OpenStreetMap-Mitwirkende.', 'https://carto.com/attributions'),
    ('Kartenstil „Satellit“', 'Luftbilder © Esri, Maxar, Earthstar Geographics und die GIS-Nutzergemeinschaft.',
        'https://www.esri.com/en-us/legal/terms/full-master-agreement'),
    ('Wege für die Arbeitsroute', 'Straßenentfernungen und Adresssuche: openrouteservice.org by HeiGIT, '
        'Daten © OpenStreetMap-Mitwirkende.', 'https://openrouteservice.org/terms-of-service/'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rechtliches & Lizenzen')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.l),
        children: [
          const Text('Datenquellen', style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.s),
          for (final (title, text, url) in _sources)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.medium, side: const BorderSide(color: AppColors.line)),
              child: ListTile(
                title: Text(title),
                subtitle: Text(text),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () => launchUrl(Uri.parse(url)),
              ),
            ),
          const SizedBox(height: AppSpace.l),
          Text(
            'Auf der Karte steht die Namensnennung hinter dem kleinen ⓘ unten links '
            '(aktuell: ${tileAttributionFor(TileStyle.voyager)}).',
            style: AppText.small,
          ),
          const SizedBox(height: AppSpace.s),
          const Text(
            'Meldungen „Gibt\'s hier“ stammen von Nutzerinnen und Nutzern der App und sind ohne Gewähr.',
            style: AppText.small,
          ),
        ],
      ),
    );
  }
}

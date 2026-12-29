// app/lib/features/profile/legal_screen.dart
//
// Rechtliches & Lizenzen: Namensnennungen der Datenquellen. Auf der Karte
// steht nur ein kleines ⓘ (beim Öffnen kurz aufgeklappt); hier alles
// vollständig. Dazu der Datenschutzhinweis zum Ausgabenbuch.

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
    ('Marken bei „Anpassen“', 'Markenliste aus Open Food Facts, verfügbar unter der Open Database License (ODbL 1.0).',
        'https://world.openfoodfacts.org/terms-of-use'),
    ('Preise (teilweise)', 'Preise aus Open Prices (Open Food Facts), verfügbar unter der Open Database License (ODbL 1.0).',
        'https://prices.openfoodfacts.org'),
    ('Prospekt-Angebote', 'Angebote via PrijsProfeet.', 'https://www.prijsprofeet.de'),
    ('Schrift der Überschriften', 'Fredoka © The Fredoka Project Authors, SIL Open Font License 1.1.',
        'https://github.com/google/fonts/blob/main/ofl/fredoka/OFL.txt'),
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
          const SizedBox(height: AppSpace.xl),
          const Text('Datenschutz: Ausgaben', key: Key('privacy-expenses'), style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.s),
          const Text(
            'Wenn du einen Kassenbon als Ausgabe speicherst, legt die App Datum, Markt, Endpreis und die '
            'Bon-Positionen (Text, Menge, Betrag, Warengruppe) an. Mit Konto werden sie auf unserem Server '
            '(Supabase) gespeichert, damit du sie auf allen Geräten siehst; ohne Konto bleiben sie auf diesem Gerät.\n\n'
            'Das Foto des Bons und der erkannte Bon-Text verlassen das Gerät nie. Die Texterkennung läuft im Browser.\n\n'
            '„Meine Ausgaben“ siehst nur du. Ausgaben in einer Gruppe sehen alle Mitglieder der Gruppe.\n\n'
            'Löschen: Einzelne Belege löschst du im Tab Ausgaben. Löschst du dein Konto, wird dein '
            'persönliches Ausgabenbuch gelöscht. Einkäufe in Gruppen bleiben dort für die Abrechnung, mit deinem '
            'Namen als ehemaliges Mitglied.\n\n'
            'In der Nutzungsmessung landen keine Beträge und keine Produktnamen, nur Zähler.',
            style: AppText.small,
          ),
        ],
      ),
    );
  }
}

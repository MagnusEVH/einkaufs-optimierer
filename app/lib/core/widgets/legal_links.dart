// app/lib/core/widgets/legal_links.dart
//
// Links „Impressum · Datenschutz“ für Startbildschirm und Profil. Die Seiten
// liegen neben der App (app/web/impressum, app/web/datenschutz).

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  static void _open(String page) => launchUrl(Uri.base.resolve('$page/'), webOnlyWindowName: '_blank');

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.legalReady) return const SizedBox.shrink();
    Widget link(String label, String page) => TextButton(
          key: Key('link_$page'),
          style: TextButton.styleFrom(foregroundColor: AppColors.inkMuted, textStyle: const TextStyle(fontSize: 13)),
          onPressed: () => _open(page),
          child: Text(label),
        );
    return Wrap(
      alignment: WrapAlignment.center,
      children: [link('Impressum', 'impressum'), link('Datenschutz', 'datenschutz')],
    );
  }
}

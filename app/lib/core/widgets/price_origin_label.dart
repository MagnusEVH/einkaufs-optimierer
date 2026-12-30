// app/lib/core/widgets/price_origin_label.dart

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/price_info.dart';
import '../theme/app_theme.dart';

/// Dezenter Hinweis, woher ein Preis stammt. Mit Quelle ist er ein Link
/// (PrijsProfeet verlangt das überall, wo die Daten erscheinen).
class PriceOriginLabel extends StatelessWidget {
  final PriceInfo price;
  const PriceOriginLabel(this.price, {super.key});

  @override
  Widget build(BuildContext context) {
    final url = price.sourceUrl;
    if (url == null) return Text(price.label, style: AppText.tiny);
    return Semantics(
      link: true,
      child: InkWell(
        onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank'),
        // Tippfläche nach unten vergrößert, der Text bleibt am Artikel
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          child: Text(price.label, style: AppText.tiny.copyWith(decoration: TextDecoration.underline)),
        ),
      ),
    );
  }
}

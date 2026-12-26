import 'package:flutter/widgets.dart';

/// Logo oder Schriftzug von Korbi. Die Vorlage ist viel größer als die Anzeige und wird mit
/// Zwischenstufen verkleinert (`FilterQuality.medium`), so bleiben die Kanten glatt.
class KorbiLogo extends StatelessWidget {
  final double height;
  final bool word;
  const KorbiLogo({super.key, required this.height}) : word = false;
  const KorbiLogo.word({super.key, required this.height}) : word = true;

  @override
  Widget build(BuildContext context) => Image.asset(
        word ? 'assets/branding/korbi_schrift.png' : 'assets/branding/korbi.png',
        height: height,
        width: height * (word ? 224 / 76 : 148 / 132),
        semanticLabel: word ? 'Korbi' : 'Logo',
        filterQuality: FilterQuality.medium,
      );
}

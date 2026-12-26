import 'package:flutter/widgets.dart';

/// Logo oder Schriftzug von Korbster. Die Vorlage ist viel größer als die Anzeige und wird mit
/// Zwischenstufen verkleinert (`FilterQuality.medium`), so bleiben die Kanten glatt.
class KorbsterLogo extends StatelessWidget {
  final double height;
  final bool word;
  const KorbsterLogo({super.key, required this.height}) : word = false;
  const KorbsterLogo.word({super.key, required this.height}) : word = true;

  @override
  Widget build(BuildContext context) => Image.asset(
        word ? 'assets/branding/korbster_schrift.png' : 'assets/branding/korbster.png',
        height: height,
        width: height * (word ? 398 / 76 : 148 / 132),
        semanticLabel: word ? 'Korbster' : 'Logo',
        filterQuality: FilterQuality.medium,
      );
}

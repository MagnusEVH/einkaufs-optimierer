// app/lib/features/stores_map/chain_style.dart

import 'package:flutter/material.dart';
import '../../core/models/store.dart';

/// Markenfarbe einer Kette für Marker, Icons und Badges.
Color chainColorFor(SupermarketChain chain) {
  switch (chain) {
    case SupermarketChain.lidl:
      return const Color(0xFF0050AA);
    case SupermarketChain.aldi_sued:
      return const Color(0xFF00205B); // dunkles Marineblau (ALDI SÜD)
    case SupermarketChain.aldi_nord:
      return const Color(0xFF1A9BD7); // helles Blau (ALDI Nord)
    case SupermarketChain.rewe:
      return const Color(0xFFCC071E);
    case SupermarketChain.netto:
      return const Color(0xFFE2A800);
    case SupermarketChain.dm:
      return const Color(0xFF2F2482);
    case SupermarketChain.rossmann:
      return const Color(0xFFC8102E);
    case SupermarketChain.edeka:
      return const Color(0xFF1B5FAA);
    case SupermarketChain.kaufland:
      return const Color(0xFFE10915);
    case SupermarketChain.penny:
      return const Color(0xFFCD1414);
    case SupermarketChain.norma:
      return const Color(0xFF00529F);
    case SupermarketChain.globus:
      return const Color(0xFF00843D);
    case SupermarketChain.mueller:
      return const Color(0xFFF26522);
    case SupermarketChain.bio:
      return const Color(0xFF4E8A2E);
    case SupermarketChain.asia:
      return const Color(0xFFB3261E);
    case SupermarketChain.international:
      return const Color(0xFF8A5A00);
    case SupermarketChain.other:
      return const Color(0xFF6B6F76); // neutral für unbekannte Ketten
  }
}

/// Schriftfarbe auf [chainColorFor]: dunkel auf hellen Markenfarben (Netto-Gelb), sonst weiß.
Color chainTextColorFor(SupermarketChain chain) {
  return chainColorFor(chain).computeLuminance() > 0.4 ? const Color(0xFF1F1A14) : Colors.white;
}

/// Zweite Markenfarbe als schmale Leiste am Marker (z. B. ALDI SÜD orange), sonst null.
Color? chainAccentFor(SupermarketChain chain) {
  switch (chain) {
    case SupermarketChain.aldi_sued:
      return const Color(0xFFF18F00);
    case SupermarketChain.aldi_nord:
      return const Color(0xFF00205B);
    case SupermarketChain.lidl:
      return const Color(0xFFFFF000);
    case SupermarketChain.netto:
      return const Color(0xFFD0021B);
    case SupermarketChain.penny:
      return const Color(0xFFFFE600);
    default:
      return null;
  }
}

/// Lesbarer Name auf dem Kartenmarker (ohne Antippen erkennbar).
String chainMarkerNameFor(SupermarketChain chain) {
  switch (chain) {
    case SupermarketChain.lidl:
      return 'Lidl';
    case SupermarketChain.aldi_sued:
      return 'ALDI SÜD';
    case SupermarketChain.aldi_nord:
      return 'ALDI Nord';
    case SupermarketChain.rewe:
      return 'REWE';
    case SupermarketChain.netto:
      return 'Netto';
    case SupermarketChain.dm:
      return 'dm';
    case SupermarketChain.rossmann:
      return 'Rossmann';
    case SupermarketChain.edeka:
      return 'EDEKA';
    case SupermarketChain.kaufland:
      return 'Kaufland';
    case SupermarketChain.penny:
      return 'Penny';
    case SupermarketChain.norma:
      return 'Norma';
    case SupermarketChain.globus:
      return 'Globus';
    case SupermarketChain.mueller:
      return 'Müller';
    case SupermarketChain.bio:
      return 'Bio';
    case SupermarketChain.asia:
      return 'Asia';
    case SupermarketChain.international:
      return 'International';
    case SupermarketChain.other:
      return 'Markt';
  }
}

/// Kurzes Label für den Marker-Badge.
String chainBadgeFor(SupermarketChain chain) {
  switch (chain) {
    case SupermarketChain.lidl:
      return 'LIDL';
    case SupermarketChain.aldi_sued:
      return 'ALDI S';
    case SupermarketChain.aldi_nord:
      return 'ALDI N';
    case SupermarketChain.rewe:
      return 'REWE';
    case SupermarketChain.netto:
      return 'NETTO';
    case SupermarketChain.dm:
      return 'dm';
    case SupermarketChain.rossmann:
      return 'ROSS';
    case SupermarketChain.edeka:
      return 'EDEKA';
    case SupermarketChain.kaufland:
      return 'KAUF';
    case SupermarketChain.penny:
      return 'PENNY';
    case SupermarketChain.norma:
      return 'NORMA';
    case SupermarketChain.globus:
      return 'GLOBUS';
    case SupermarketChain.mueller:
      return 'MÜLLER';
    case SupermarketChain.bio:
      return 'BIO';
    case SupermarketChain.asia:
      return 'ASIA';
    case SupermarketChain.international:
      return 'INTL';
    case SupermarketChain.other:
      return 'MARKT';
  }
}

/// Icon je Ladentyp.
IconData chainIconFor(SupermarketChain chain) {
  if (chain.isDrugstore) return Icons.sanitizer_outlined;
  if (chain == SupermarketChain.bio) return Icons.eco_outlined;
  if (chain.isSpecialty) return Icons.public_rounded;
  return Icons.shopping_basket_rounded;
}

/// Name für Läden ohne Kette (Asia, Bio, „Markt“): der eigene Name, gekürzt; sonst null.
String? storeOwnNameLabel(Store store) {
  final chain = store.chain;
  final named = chain == SupermarketChain.other || chain.isSpecialty || chain == SupermarketChain.bio;
  if (!named) return null;
  final label = store.name.trim();
  if (label.isEmpty) return null;
  return label.length > 16 ? '${label.substring(0, 15)}…' : label;
}

/// Beschriftung neben dem Badge: Ort für Ketten, Name für Läden ohne Kette.
String storeMarkerLabel(Store store) {
  final chain = store.chain;
  final named = chain == SupermarketChain.other || chain.isSpecialty || chain == SupermarketChain.bio;
  final label = named ? store.name : (store.city ?? store.district ?? '');
  return label.length > 18 ? '${label.substring(0, 17)}…' : label;
}

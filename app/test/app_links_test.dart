// „App öffnen“ führt auf jedem Gerät in den richtigen Store.
import 'package:einkaufs_optimierer/core/services/app_links.dart';
import 'package:einkaufs_optimierer/core/services/loyalty_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Uri uriFor(String id, TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    return AppLinks.programAppUri(LoyaltyService.byId(id)!);
  }

  // Paketnamen laut Google-Play-Eintrag des Händlers (Stand 27.12.2026).
  const packages = {
    'netto': 'com.valuephone.vpnetto',
    'aldi_sued': 'de.apptiv.business.android.aldi_de',
    'aldi_nord': 'de.aldiNord.android',
  };

  packages.forEach((id, package) {
    test('$id öffnet auf Android Google Play', () {
      expect(uriFor(id, TargetPlatform.android).toString(), 'https://play.google.com/store/apps/details?id=$package');
    });

    test('$id öffnet auf dem iPhone weiter den App Store', () {
      expect(uriFor(id, TargetPlatform.iOS).host, 'apps.apple.com');
    });
  });

  test('Auf Android führt kein Programm in den App Store von Apple', () {
    for (final p in LoyaltyService.programs) {
      expect(uriFor(p.id, TargetPlatform.android).host, isNot('apps.apple.com'), reason: p.id);
    }
  });
}

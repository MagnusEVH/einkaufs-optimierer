// app/lib/features/stores_map/store_clustering.dart
//
// Läden zusammenfassen wie bei Google Maps: Je weiter herausgezoomt, desto
// mehr Läden fallen in eine Gruppe (Kreis mit Anzahl). Ab Straßenebene
// ([clusterUntilZoom]) steht jeder Laden einzeln auf der Karte.
//
// Verfahren wie Supercluster/MarkerClusterer: Für jede ganze Zoomstufe
// werden die Läden in Bildschirm-Pixel umgerechnet; ein noch freier Laden
// sammelt alle freien Läden im Umkreis von [clusterRadiusPx] Pixeln ein.
// Gleiche Zoomstufe → gleiche Gruppen, egal wohin man schiebt.

import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

import '../../core/models/store.dart';

/// Ab dieser Zoomstufe (≈ Straßenebene) jeder Laden einzeln.
const clusterUntilZoom = 16;

/// Läden, die auf dem Bildschirm näher als so viele Pixel liegen, bilden eine Gruppe.
/// Etwa die Breite eines Markers, damit sich einzelne Marker nicht überdecken.
const clusterRadiusPx = 60.0;

class StoreCluster {
  StoreCluster(this.center, this.stores);

  /// Schwerpunkt der Gruppe (bei einem Laden: der Laden selbst).
  final LatLng center;
  final List<Store> stores;

  int get count => stores.length;
  bool get isSingle => stores.length == 1;

  LatLngBounds get bounds => LatLngBounds.fromPoints([for (final s in stores) LatLng(s.latitude, s.longitude)]);
}

/// Web-Mercator wie die Kartenkacheln: Weltbreite = 256 · 2^zoom Pixel.
double _px(double lon, double scale) => (lon + 180) / 360 * scale;
double _py(double lat, double scale) {
  final s = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
  return (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * scale;
}

double _lon(double x, double scale) => x / scale * 360 - 180;
double _lat(double y, double scale) {
  final n = math.pi * (1 - 2 * y / scale);
  return math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi;
}

/// Fasst [stores] für die ganze Zoomstufe [zoom] zusammen. Jeder Laden steckt in genau einer Gruppe.
List<StoreCluster> clusterStores(
  List<Store> stores,
  int zoom, {
  double radiusPx = clusterRadiusPx,
  int untilZoom = clusterUntilZoom,
}) {
  if (zoom >= untilZoom) {
    return [for (final s in stores) StoreCluster(LatLng(s.latitude, s.longitude), [s])];
  }
  final scale = 256.0 * math.pow(2, zoom);
  final n = stores.length;
  final xs = List<double>.generate(n, (i) => _px(stores[i].longitude, scale));
  final ys = List<double>.generate(n, (i) => _py(stores[i].latitude, scale));

  // Raster mit Zellgröße = Radius: Nachbarn im Radius liegen in den 3×3 Zellen ringsum.
  int cell(double v) => (v / radiusPx).floor();
  int key(int cx, int cy) => cx * 2097152 + cy; // < 2^53, auch im Web exakt
  final grid = <int, List<int>>{};
  for (var i = 0; i < n; i++) {
    grid.putIfAbsent(key(cell(xs[i]), cell(ys[i])), () => []).add(i);
  }

  final r2 = radiusPx * radiusPx;
  List<int> neighbours(int i, bool Function(int) keep) {
    final res = <int>[];
    final cx = cell(xs[i]), cy = cell(ys[i]);
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (final j in grid[key(cx + dx, cy + dy)] ?? const <int>[]) {
          if (!keep(j)) continue;
          final ddx = xs[j] - xs[i], ddy = ys[j] - ys[i];
          if (ddx * ddx + ddy * ddy <= r2) res.add(j);
        }
      }
    }
    return res;
  }

  // Dichteste Stellen zuerst als Gruppenkern: Gruppen sitzen dort, wo die Läden sind,
  // statt zufällig am Rand einer Stadt zu beginnen.
  final density = List<int>.generate(n, (i) => neighbours(i, (_) => true).length);
  final order = List<int>.generate(n, (i) => i)
    ..sort((a, b) => density[b] != density[a] ? density[b] - density[a] : a - b);

  final taken = List<bool>.filled(n, false);
  final groups = <_Group>[];
  for (final i in order) {
    if (taken[i]) continue;
    final members = neighbours(i, (j) => !taken[j]);
    for (final m in members) {
      taken[m] = true;
    }
    groups.add(_Group(members, xs, ys));
  }

  // Schwerpunkte zweier Gruppen können näher rücken als die Kerne. Liegen sie
  // näher als ein halber Radius, würden sich die Kreise überdecken → zusammenlegen.
  _mergeClose(groups, radiusPx / 2);

  return [
    for (final g in groups)
      if (g.members.length == 1)
        StoreCluster(LatLng(stores[g.members.first].latitude, stores[g.members.first].longitude), [stores[g.members.first]])
      else
        StoreCluster(LatLng(_lat(g.y, scale), _lon(g.x, scale)), [for (final m in g.members) stores[m]]),
  ];
}

class _Group {
  _Group(this.members, List<double> xs, List<double> ys) {
    for (final m in members) {
      _sx += xs[m];
      _sy += ys[m];
    }
  }

  final List<int> members;
  double _sx = 0, _sy = 0;
  double get x => _sx / members.length;
  double get y => _sy / members.length;

  void absorb(_Group o) {
    members.addAll(o.members);
    _sx += o._sx;
    _sy += o._sy;
  }
}

void _mergeClose(List<_Group> groups, double minPx) {
  final min2 = minPx * minPx;
  var merged = true;
  while (merged) {
    merged = false;
    final grid = <int, List<int>>{};
    int cell(double v) => (v / minPx).floor();
    int key(int cx, int cy) => cx * 2097152 + cy;
    for (var i = 0; i < groups.length; i++) {
      grid.putIfAbsent(key(cell(groups[i].x), cell(groups[i].y)), () => []).add(i);
    }
    final gone = List<bool>.filled(groups.length, false);
    for (var i = 0; i < groups.length; i++) {
      if (gone[i]) continue;
      final g = groups[i];
      final cx = cell(g.x), cy = cell(g.y);
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          for (final j in grid[key(cx + dx, cy + dy)] ?? const <int>[]) {
            if (j <= i || gone[j]) continue;
            final ddx = groups[j].x - g.x, ddy = groups[j].y - g.y;
            if (ddx * ddx + ddy * ddy < min2) {
              g.absorb(groups[j]);
              gone[j] = true;
              merged = true;
            }
          }
        }
      }
    }
    if (merged) {
      final keep = [for (var i = 0; i < groups.length; i++) if (!gone[i]) groups[i]];
      groups
        ..clear()
        ..addAll(keep);
    }
  }
}

/// Abstand zweier Punkte in Bildschirm-Pixeln bei [zoom] (für Tests und Antippen).
double pixelDistance(LatLng a, LatLng b, num zoom) {
  final scale = 256.0 * math.pow(2, zoom);
  final dx = _px(a.longitude, scale) - _px(b.longitude, scale);
  final dy = _py(a.latitude, scale) - _py(b.latitude, scale);
  return math.sqrt(dx * dx + dy * dy);
}

// app/lib/features/optimizer/trip_mode_panel.dart
//
// Arbeitsroute: Von hier / Zur Arbeit / Nach Hause, Anzahl Stopps, Abfahrt.
// Dazu das Blatt "Meine Orte" (Zuhause und Arbeit, nur auf diesem Gerät).

import 'package:flutter/material.dart';

import '../../core/services/location_service.dart';
import '../../core/services/my_places_service.dart';
import '../../core/services/route_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/named_field.dart';

enum TripMode { here, toWork, toHome }

/// 24-Stunden-Format ("07:05"), unabhängig von der Spracheinstellung.
String hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class TripModePanel extends StatelessWidget {
  final TripMode mode;
  final int stops;
  final TimeOfDay departure;
  final ValueChanged<TripMode> onModeChanged;
  final ValueChanged<int> onStopsChanged;
  final ValueChanged<TimeOfDay> onDepartureChanged;

  const TripModePanel({
    super.key,
    required this.mode,
    required this.stops,
    required this.departure,
    required this.onModeChanged,
    required this.onStopsChanged,
    required this.onDepartureChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MyPlacesService.revision,
      builder: (context, _, __) {
        final commute = mode != TripMode.here;
        final from = mode == TripMode.toWork ? MyPlacesService.home : MyPlacesService.work;
        final to = mode == TripMode.toWork ? MyPlacesService.work : MyPlacesService.home;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TripMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: TripMode.here, icon: Icon(Icons.my_location_rounded, size: 18), label: Text('Von hier')),
                ButtonSegment(value: TripMode.toWork, icon: Icon(Icons.work_outline_rounded, size: 18), label: Text('Zur Arbeit')),
                ButtonSegment(value: TripMode.toHome, icon: Icon(Icons.home_outlined, size: 18), label: Text('Nach Hause')),
              ],
              selected: {mode},
              onSelectionChanged: (s) => onModeChanged(s.first),
            ),
            const SizedBox(height: AppSpace.s),
            if (commute && (from == null || to == null))
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.place_outlined, color: AppColors.primary),
                  title: const Text('Zuhause und Arbeit festlegen'),
                  subtitle: const Text('Dann plant die App Einkäufe auf deinem Weg. Gespeichert nur auf diesem Gerät.'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showMyPlacesSheet(context),
                ),
              )
            else if (commute)
              Row(children: [
                Expanded(
                  child: Text(
                    '${_short(from!.label)} → ${_short(to!.label)}',
                    style: AppText.small,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text('Los ${hhmm(departure)}'),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: departure);
                    if (t != null) onDepartureChanged(t);
                  },
                ),
                IconButton(
                  tooltip: 'Orte ändern',
                  icon: const Icon(Icons.edit_location_alt_outlined),
                  onPressed: () => showMyPlacesSheet(context),
                ),
              ]),
            const SizedBox(height: AppSpace.xs),
            Row(children: [
              const Text('Stopps', style: AppText.small),
              const SizedBox(width: AppSpace.m),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('1')),
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 3, label: Text('3')),
                ],
                selected: {stops},
                onSelectionChanged: (s) => onStopsChanged(s.first),
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
              ),
              const SizedBox(width: AppSpace.s),
              const Expanded(child: Text('höchstens', style: AppText.tiny)),
            ]),
          ],
        );
      },
    );
  }

  static String _short(String label) {
    final first = label.split(',').first.trim();
    return first.isEmpty ? 'Ort' : first;
  }
}

/// Blatt "Meine Orte": Zuhause und Arbeit suchen oder den Standort nehmen.
Future<void> showMyPlacesSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _MyPlacesSheet(),
  );
}

class _MyPlacesSheet extends StatefulWidget {
  const _MyPlacesSheet();

  @override
  State<_MyPlacesSheet> createState() => _MyPlacesSheetState();
}

class _MyPlacesSheetState extends State<_MyPlacesSheet> {
  bool _editingHome = true;
  final _search = TextEditingController();
  List<Place> _results = const [];
  String? _error;
  bool _busy = false;

  String get _searchName => _editingHome ? 'Adresse Zuhause suchen' : 'Adresse der Arbeit suchen';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final q = _search.text.trim();
    if (q.length < 3) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await RouteService.geocode(q);
      setState(() => _results = r);
      if (r.isEmpty) setState(() => _error = 'Nichts gefunden. Straße und Ort probieren.');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose(Place p) async {
    if (_editingHome) {
      await MyPlacesService.setHome(p);
    } else {
      await MyPlacesService.setWork(p);
    }
    setState(() {
      _results = const [];
      _search.clear();
      // Nach Zuhause gleich Arbeit fragen, wenn sie noch fehlt
      if (_editingHome && MyPlacesService.work == null) _editingHome = false;
    });
  }

  Future<void> _useLocation() async {
    final label = 'Standort vom ${hhmm(TimeOfDay.now())}';
    final l = await LocationService.getCurrentLocation();
    await _choose(Place(label: label, latitude: l.latitude, longitude: l.longitude));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ValueListenableBuilder<int>(
          valueListenable: MyPlacesService.revision,
          builder: (context, _, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xs),
                child: Text('Meine Orte', style: AppText.title),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.l),
                child: Text(
                    'Nur auf diesem Gerät gespeichert. Für Adresssuche und Wege gehen Suchtext, Start und Ziel '
                    'über unseren Server an openrouteservice.',
                    style: AppText.small),
              ),
              const SizedBox(height: AppSpace.s),
              _placeTile(true, Icons.home_outlined, 'Zuhause', MyPlacesService.home),
              _placeTile(false, Icons.work_outline_rounded, 'Arbeit', MyPlacesService.work),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, 0),
                child: NamedField(
                  name: _searchName,
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _find(),
                    decoration: InputDecoration(
                      hint: QuietHint(_searchName),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _busy
                          ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                          : IconButton(tooltip: 'Adresse suchen', icon: const Icon(Icons.arrow_forward_rounded), onPressed: _find),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.xs, AppSpace.l, 0),
                  child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
                ),
              for (final p in _results)
                ListTile(dense: true, leading: const Icon(Icons.place_outlined), title: Text(p.label), onTap: () => _choose(p)),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.xs, AppSpace.l, AppSpace.l),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.my_location_rounded),
                  label: Text(_editingHome ? 'Aktuellen Standort als Zuhause' : 'Aktuellen Standort als Arbeit'),
                  onPressed: _useLocation,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeTile(bool home, IconData icon, String title, Place? place) {
    final active = _editingHome == home;
    return ListTile(
      selected: active,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(place?.label ?? 'Noch nicht festgelegt', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: active ? const Icon(Icons.edit_rounded, size: 18) : null,
      onTap: () => setState(() {
        _editingHome = home;
        _results = const [];
        _error = null;
      }),
    );
  }
}

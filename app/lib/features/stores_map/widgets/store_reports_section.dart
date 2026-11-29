// app/lib/features/stores_map/widgets/store_reports_section.dart
//
// Im Laden-Detail: was andere hier gemeldet haben („Gibt's hier“) und der
// Knopf zum Melden. Ohne Konto nur der Knopf (er erklärt dann die Anmeldung).

import 'package:flutter/material.dart';

import '../../../core/models/store.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/services/where_to_buy.dart';
import '../../../core/theme/app_theme.dart';
import 'report_sheet.dart';

class StoreReportsSection extends StatefulWidget {
  const StoreReportsSection({super.key, required this.store, this.api = const ProductReportApi()});
  final Store store;
  final ProductReportApi api;

  @override
  State<StoreReportsSection> createState() => _StoreReportsSectionState();
}

class _StoreReportsSectionState extends State<StoreReportsSection> {
  List<ProductReport> _reports = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StoreReportsSection old) {
    super.didUpdateWidget(old);
    if (old.store.id != widget.store.id) {
      _reports = const [];
      _load();
    }
  }

  Future<void> _load() async {
    if (!widget.api.available) return;
    final id = widget.store.id;
    try {
      final r = await widget.api.forStore(id);
      if (mounted && widget.store.id == id) setState(() => _reports = r);
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _report() async {
    final ok = await showReportSheet(context, storeId: widget.store.id, storeName: widget.store.name, api: widget.api);
    if (ok) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Danke! Andere sehen jetzt, dass es das hier gibt.')));
      }
    }
  }

  Future<void> _withdraw(ProductReport r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Meldung „${r.product}“ zurückziehen?'),
        content: const Text('Meldungen anderer bleiben stehen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Behalten')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Zurückziehen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.api.remove(widget.store.id, r.product);
      await _load();
    } on AccountException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final shown = _reports.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (shown.isNotEmpty) ...[
          const Text("Gibt's hier (gemeldet)", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkMuted)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final r in shown)
              Opacity(
                opacity: r.isFaded(now) ? 0.5 : 1,
                child: InputChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${r.product} · ${formatAgo(r.lastReported, now)}'
                    '${r.lastPriceCents != null ? ' · ${euro(r.lastPriceCents!)}' : ''}'
                    '${r.reports > 1 ? ' · ${r.reports}×' : ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  avatar: r.mine ? const Icon(Icons.person_outline_rounded, size: 16) : null,
                  tooltip: r.mine ? 'Deine Meldung, antippen zum Zurückziehen' : null,
                  onPressed: r.mine ? () => _withdraw(r) : null,
                ),
              ),
          ]),
          if (_reports.length > shown.length)
            Text('und ${_reports.length - shown.length} weitere', style: AppText.small),
          const SizedBox(height: 6),
        ],
        if (_error != null) Text(_error!, style: AppText.small),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.add_location_alt_outlined, size: 20),
            label: const Text("Gibt's hier melden"),
            onPressed: _report,
          ),
        ),
      ],
    );
  }
}


// app/lib/features/stores_map/widgets/report_sheet.dart
//
// „Gibt's hier“ melden: Produkt (mit Vorschlägen) und freiwillig der Preis.
// Gemeldet wird für alle Konten sichtbar (ohne Namen), siehe where_to_buy.dart.

import 'package:flutter/material.dart';

import '../../../core/services/german_number.dart';
import '../../../core/services/grundartikel.dart';
import '../../../core/services/specialty_items.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/services/where_to_buy.dart';
import '../../../core/theme/app_theme.dart';

/// "3,49" / "3.49" / "3" → Cent; leer → null; Unsinn oder über 1.000 € → -1.
int? parsePriceCents(String text) {
  final t = text.trim().replaceAll('€', '').replaceAll(' ', '');
  if (t.isEmpty) return null;
  final v = parseGermanNumber(t);
  if (v == null || v <= 0 || v > 1000) return -1;
  return (v * 100).round();
}

/// Öffnet das Melden. true = gemeldet.
Future<bool> showReportSheet(
  BuildContext context, {
  required String storeId,
  required String storeName,
  String initialProduct = '',
  ProductReportApi api = const ProductReportApi(),
}) async {
  if (!api.available) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("„Gibt's hier“ melden"),
        content: Text(SupabaseService.isDemoMode
            ? 'Melden geht nur mit Konto. Diese Version läuft ohne Server.'
            : 'Melden geht nur mit Konto. Bitte im Profil anmelden.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
    return false;
  }
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _ReportSheet(storeId: storeId, storeName: storeName, initialProduct: initialProduct, api: api),
  );
  return ok == true;
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.storeId, required this.storeName, required this.initialProduct, required this.api});
  final String storeId;
  final String storeName;
  final String initialProduct;
  final ProductReportApi api;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  late final _product = TextEditingController(text: widget.initialProduct);
  final _price = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _product.dispose();
    _price.dispose();
    super.dispose();
  }

  List<String> get _suggestions {
    final q = _product.text;
    final names = <String>[
      for (final s in SpecialtyItem.search(q, limit: 4)) s.name,
      for (final g in Grundartikel.search(q, limit: 4)) g.name,
    ];
    return names.toSet().where((n) => n.toLowerCase() != q.trim().toLowerCase()).take(6).toList();
  }

  Future<void> _submit() async {
    final product = _product.text.trim();
    final price = parsePriceCents(_price.text);
    if (product.length < 2) return setState(() => _error = 'Bitte das Produkt eingeben.');
    if (price == -1) return setState(() => _error = 'Preis bitte wie 3,49 eingeben (bis 1.000 €) oder leer lassen.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.report(widget.storeId, product, priceCents: price);
      if (mounted) Navigator.pop(context, true);
    } on AccountException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _suggestions;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, MediaQuery.of(context).viewInsets.bottom + AppSpace.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text("Gibt's hier", style: AppText.title),
          const SizedBox(height: AppSpace.xs),
          Text(widget.storeName, style: AppText.small),
          const SizedBox(height: AppSpace.m),
          TextField(
            controller: _product,
            autofocus: widget.initialProduct.isEmpty,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Was gibt es hier?', hintText: 'z. B. Kimchi, Pelmeni, Sucuk'),
            onChanged: (_) => setState(() {}),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s),
            Wrap(spacing: AppSpace.s, runSpacing: AppSpace.xs, children: [
              for (final s in suggestions)
                ActionChip(
                  label: Text(s),
                  onPressed: () => setState(() => _product.text = s),
                ),
            ]),
          ],
          const SizedBox(height: AppSpace.s),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Preis (freiwillig)', suffixText: '€', hintText: '3,49'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpace.s),
          const Text(
            'Alle mit Konto sehen die Meldung mit Datum, aber nicht, wer gemeldet hat.',
            style: AppText.small,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.s),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
          const SizedBox(height: AppSpace.m),
          FilledButton.icon(
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_rounded),
            label: const Text('Melden'),
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}

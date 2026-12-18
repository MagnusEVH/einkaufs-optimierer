// app/lib/features/wallet/receipt_inbox_card.dart
//
// Bon-Postfach im Angebote-Tab: eigene Weiterleitungs-Adresse (kopieren, neu
// erzeugen) und offene eBons zum Einlesen. Einlesen reicht das PDF an bon.html
// weiter, dort wie gewohnt prüfen und übernehmen.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/bon_handoff/bon_handoff.dart';
import '../../core/services/receipt_inbox_service.dart';
import '../../core/theme/app_theme.dart';

void _openBonPage() => launchUrl(Uri.base.resolve('bon.html#postfach'), webOnlyWindowName: '_self');

class ReceiptInboxCard extends StatefulWidget {
  final ReceiptInboxApi api;
  final bool Function(String base64) stash;
  final VoidCallback openBonPage;
  const ReceiptInboxCard({super.key, this.api = const ReceiptInboxApi(), this.stash = stashBonPdf, this.openBonPage = _openBonPage});

  @override
  State<ReceiptInboxCard> createState() => _ReceiptInboxCardState();
}

class _ReceiptInboxCardState extends State<ReceiptInboxCard> {
  String? _address;
  List<InboxReceipt> _pending = const [];
  bool _busy = false;

  ReceiptInboxApi get api => widget.api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool renew = false}) async {
    if (!api.available) return;
    final code = await api.code(renew: renew);
    final pending = await api.pending();
    if (!mounted) return;
    setState(() {
      _address = code == null ? null : forwardAddress(api.baseAddress, code);
      _pending = pending;
    });
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _address!));
    if (mounted) _say('Adresse kopiert');
  }

  Future<void> _renew() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Neue Adresse?'),
        content: const Text('Die alte Adresse nimmt dann nichts mehr an. Weiterleitungen in deinem Mailprogramm musst du anpassen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Neue Adresse')),
        ],
      ),
    );
    if (ok == true) await _load(renew: true);
  }

  Future<void> _read(InboxReceipt r) async {
    setState(() => _busy = true);
    final pdf = await api.take(r.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (pdf != null) _pending = [for (final p in _pending) if (p.id != r.id) p];
    });
    if (pdf == null) return _say('Der eBon ließ sich nicht laden. Bitte später noch einmal.');
    if (!widget.stash(pdf)) return _say('Der eBon ist zu groß für den Browser-Speicher.');
    widget.openBonPage();
  }

  @override
  Widget build(BuildContext context) {
    if (_address == null) return const SizedBox.shrink();
    return Card(
      key: const Key('receipt_inbox_card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('eBons per Mail', style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.xs),
          const Text('Leite eBon-Mails (z. B. von REWE) an diese Adresse weiter. Sie landen hier zum Einlesen.', style: AppText.small),
          const SizedBox(height: AppSpace.s),
          Row(children: [
            Expanded(child: SelectableText(_address!, key: const Key('receipt_inbox_address'), style: AppText.body)),
            IconButton(tooltip: 'Adresse kopieren', icon: const Icon(Icons.copy, size: 18), onPressed: _copy),
          ]),
          for (final r in _pending)
            ListTile(
              key: Key('receipt_inbox_${r.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.inkMuted),
              title: Text(r.title, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${r.receivedAt.day}.${r.receivedAt.month}. ${r.receivedAt.hour}:${'${r.receivedAt.minute}'.padLeft(2, '0')}', style: AppText.tiny),
              trailing: TextButton(onPressed: _busy ? null : () => _read(r), child: const Text('Einlesen')),
            ),
          if (_pending.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.xs),
              child: Text('Gerade keine eBons im Postfach.', style: AppText.tiny),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: _renew, child: const Text('Neue Adresse erzeugen')),
          ),
        ]),
      ),
    );
  }
}

// app/lib/features/shopping_list/paste_list_sheet.dart
//
// "Liste einfügen": Text vom Zettel (iPhone Live Text), aus Notizen oder einer
// Nachricht einfügen, Vorschau prüfen, übernehmen. Jede Zeile wird ein Artikel.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/item_icons.dart';
import '../../core/services/list_paste.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';

/// Öffnet das Blatt. Liefert die gewählten Zeilen (bereinigter Text) oder null.
Future<List<String>?> showPasteListSheet(BuildContext context, {required List<String> existingNames}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (_) => PasteListSheet(existingNames: existingNames),
  );
}

class PasteListSheet extends StatefulWidget {
  final List<String> existingNames;
  const PasteListSheet({super.key, required this.existingNames});

  @override
  State<PasteListSheet> createState() => _PasteListSheetState();
}

class _PasteListSheetState extends State<PasteListSheet> {
  final _controller = TextEditingController();
  List<PastedItem> _items = const [];
  final Set<int> _off = {}; // abgewählte Zeilen

  @override
  void initState() {
    super.initState();
    _controller.addListener(_reparse);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reparse() {
    final items = ListPaste.parse(_controller.text, existing: widget.existingNames);
    setState(() {
      _items = items;
      _off
        ..clear()
        // Was schon auf der Liste steht, ist vorab abgewählt
        ..addAll([for (var i = 0; i < items.length; i++) if (items[i].duplicate) i]);
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Die Zwischenablage ist leer. Kopiere zuerst den Text vom Zettel.')),
      );
      return;
    }
    _controller.text = _controller.text.trim().isEmpty ? text : '${_controller.text}\n$text';
  }

  @override
  Widget build(BuildContext context) {
    final chosen = [for (var i = 0; i < _items.length; i++) if (!_off.contains(i)) _items[i]];
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xs),
                child: Row(children: [
                  const Expanded(child: Text('Liste einfügen', style: AppText.title)),
                  TextButton.icon(
                    icon: const Icon(Icons.content_paste_rounded, size: 18),
                    label: const Text('Einfügen'),
                    onPressed: _pasteFromClipboard,
                  ),
                ]),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.l),
                child: Text(
                  'Zettel: Kamera aufs Papier halten, unten rechts auf das Text-Symbol tippen, '
                  '„Alle kopieren“ – dann hier einfügen. Jede Zeile wird ein Artikel, Mengen wie „2x“ oder „500 g“ werden erkannt.',
                  style: AppText.small,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, AppSpace.s),
                child: TextField(
                  controller: _controller,
                  minLines: 3,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(hintText: 'Milch\n2x Butter\n500 g Erdbeeren'),
                ),
              ),
              if (_items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.xs),
                  child: Text('${_items.length} erkannt', style: AppText.tiny),
                ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final it = _items[i];
                    final on = !_off.contains(i);
                    return CheckboxListTile(
                      dense: true,
                      value: on,
                      onChanged: (v) => setState(() => v == true ? _off.remove(i) : _off.add(i)),
                      secondary: Text(ItemIcons.iconFor(it.name), style: const TextStyle(fontSize: 22)),
                      title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: (it.amount.isDefault && !it.duplicate)
                          ? null
                          : Text([
                              if (!it.amount.isDefault) it.amount.label,
                              if (it.duplicate) 'steht schon auf der Liste',
                            ].join(' · ')),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpace.l),
                child: FilledButton(
                  onPressed: chosen.isEmpty
                      ? null
                      : () {
                          Telemetry.track('list_pasted', props: {'items': chosen.length});
                          Navigator.pop(context, [for (final c in chosen) c.text]);
                        },
                  child: Text(chosen.isEmpty
                      ? 'Übernehmen'
                      : '${chosen.length} ${chosen.length == 1 ? 'Artikel' : 'Artikel'} übernehmen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

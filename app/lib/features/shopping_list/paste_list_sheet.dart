// app/lib/features/shopping_list/paste_list_sheet.dart
//
// "Liste einfügen": Text vom Zettel (Foto in der App oder iPhone Live Text),
// aus Notizen oder einer Nachricht einfügen, Vorschau prüfen, übernehmen.
// Jede Zeile wird ein Artikel.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/item_icons.dart';
import '../../core/services/list_paste.dart';
import '../../core/services/telemetry.dart';
import '../../core/services/zettel_scanner.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/named_field.dart';
import '../../core/widgets/item_tile.dart';
import 'item_sheet.dart' show listSheetButton, listSheetShape;
import 'list_baskets.dart' show basketColor;

/// Foto wählen und Text erkennen. Null = abgebrochen.
typedef PhotoTextReader = Future<String?> Function(ImageSource source);

/// Standard: Bildwähler (Kamera oder Fotos) + Texterkennung im Browser.
Future<String?> readZettelPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(source: source);
  if (file == null) return null;
  return ZettelScanner.scan(file.path);
}

/// Öffnet das Blatt. Liefert die gewählten Zeilen (bereinigter Text) oder null.
/// [photoText] ersetzt Bildwahl und Texterkennung (Tests); ohne Angabe gibt es
/// den Foto-Knopf nur, wo die Texterkennung läuft (Web-App).
Future<List<String>?> showPasteListSheet(
  BuildContext context, {
  required List<String> existingNames,
  PhotoTextReader? photoText,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.paper,
    shape: listSheetShape,
    builder: (_) => PasteListSheet(existingNames: existingNames, photoText: photoText),
  );
}

class PasteListSheet extends StatefulWidget {
  final List<String> existingNames;
  final PhotoTextReader? photoText;
  const PasteListSheet({super.key, required this.existingNames, this.photoText});

  @override
  State<PasteListSheet> createState() => _PasteListSheetState();
}

class _PasteListSheetState extends State<PasteListSheet> {
  final _controller = TextEditingController();
  List<PastedItem> _items = const [];
  final Set<int> _off = {}; // abgewählte Zeilen
  bool _scanning = false;

  PhotoTextReader? get _photoReader =>
      widget.photoText ?? (ZettelScanner.isSupported ? readZettelPhoto : null);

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
    _append(text);
  }

  void _append(String text) {
    _controller.text = _controller.text.trim().isEmpty ? text : '${_controller.text}\n$text';
  }

  Future<void> _scanPhoto(ImageSource source) async {
    final reader = _photoReader;
    if (reader == null || _scanning) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _scanning = true);
    String? text;
    String? error;
    try {
      text = await reader(source);
    } catch (e) {
      error = e.toString().replaceAll('Exception: ', '').replaceAll('Error: ', '');
    }
    if (!mounted) return;
    setState(() => _scanning = false);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (text == null) return; // abgebrochen
    final before = _items.length;
    if (text.trim().isNotEmpty) _append(text);
    final found = _items.length - before;
    Telemetry.track('list_scanned', props: {'items': found < 0 ? 0 : found});
    if (found <= 0) {
      messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 6),
        content: Text('Nichts erkannt. Gerade von oben und hell fotografieren. '
            'Handschrift liest die App schlecht, dafür Live Text nutzen und einfügen.'),
      ));
    }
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
              // Scrollt gemeinsam, damit neben der Tastatur nichts überläuft
              Flexible(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xs),
                      child: Row(children: [
                        Expanded(child: Text('Liste einfügen', style: AppText.round.copyWith(fontSize: 21))),
                        if (_photoReader != null)
                          PopupMenuButton<ImageSource>(
                            key: const Key('zettel-foto'),
                            enabled: !_scanning,
                            tooltip: 'Zettel fotografieren',
                            onSelected: _scanPhoto,
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: ImageSource.camera,
                                child: ListTile(leading: Icon(Icons.photo_camera_outlined), title: Text('Zettel fotografieren')),
                              ),
                              PopupMenuItem(
                                value: ImageSource.gallery,
                                child: ListTile(leading: Icon(Icons.photo_library_outlined), title: Text('Foto auswählen')),
                              ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpace.s),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.photo_camera_outlined, size: 18, color: Theme.of(context).colorScheme.primary),
                                const SizedBox(width: 6),
                                Text('Foto', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w500)),
                              ]),
                            ),
                          ),
                        TextButton.icon(
                          icon: const Icon(Icons.content_paste_rounded, size: 18),
                          label: const Text('Einfügen'),
                          onPressed: _pasteFromClipboard,
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
                      child: Text(
                        _photoReader != null
                            ? 'Gedruckter Zettel: „Foto“ tippen. Handschrift: iPhone-Kamera aufs Papier, Text-Symbol unten rechts, '
                                '„Alle kopieren“, dann hier einfügen. Jede Zeile wird ein Artikel, Mengen wie „2x“ oder „500 g“ werden erkannt.'
                            : 'Zettel: Kamera aufs Papier halten, unten rechts auf das Text-Symbol tippen, '
                                '„Alle kopieren“, dann hier einfügen. Jede Zeile wird ein Artikel, Mengen wie „2x“ oder „500 g“ werden erkannt.',
                        style: AppText.small.copyWith(height: 1.35, color: AppColors.slate),
                      ),
                    ),
                    if (_scanning)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, 0),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          LinearProgressIndicator(),
                          SizedBox(height: AppSpace.xs),
                          Text('Zettel wird gelesen … beim ersten Mal lädt die Texterkennung (Internet nötig).', style: AppText.tiny),
                        ]),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, AppSpace.s),
                      child: NamedField(name: 'Liste einfügen', child: TextField(
                        controller: _controller,
                        minLines: 3,
                        maxLines: 6,
                        keyboardType: TextInputType.multiline,
                        style: const TextStyle(fontSize: 17, height: 1.4, letterSpacing: 0, color: AppColors.primary),
                        decoration: const InputDecoration(
                          hint: ExcludeSemantics(
                            child: Text('Milch\n2x Butter\n500 g Erdbeeren',
                                style: TextStyle(fontSize: 17, height: 1.4, letterSpacing: 0, color: AppColors.slate)),
                          ),
                          fillColor: AppColors.surface,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(AppRadius.m)),
                            borderSide: BorderSide(color: AppColors.slate),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(AppRadius.m)),
                            borderSide: BorderSide(color: AppColors.bordeaux, width: 2),
                          ),
                        ),
                      )),
                    ),
                    if (_items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.xs),
                        child: Text('${_items.length} erkannt', style: AppText.tiny),
                      ),
                    for (final (i, it) in _items.indexed)
                      CheckboxListTile(
                        visualDensity: VisualDensity.standard,
                        value: !_off.contains(i),
                        onChanged: (v) => setState(() => v == true ? _off.remove(i) : _off.add(i)),
                        secondary: ItemIconBox(ItemIcons.iconFor(it.name), color: basketColor(ItemIcons.categoryFor(it.name).id)),
                        title: Text(it.name,
                            style: const TextStyle(fontSize: 16, fontFamily: AppText.strong, fontWeight: FontWeight.w500, color: AppColors.primary)),
                        subtitle: (it.amount.isDefault && !it.duplicate)
                            ? null
                            : Text([
                                if (!it.amount.isDefault) it.amount.label,
                                if (it.duplicate) 'steht schon auf der Liste',
                              ].join(' · ')),
                      ),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpace.l),
                child: FilledButton(
                  style: listSheetButton,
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

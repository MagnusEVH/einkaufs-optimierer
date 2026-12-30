// app/lib/core/widgets/named_field.dart

import 'package:flutter/material.dart';

/// Textfeld ohne sichtbares Label: Der Platzhalter verschwindet beim Tippen,
/// und mit ihm der Name für VoiceOver/TalkBack. Hier hängt [name] fest am Feld,
/// der Platzhalter dazu ist ein [QuietHint]. Den Namen nicht erst beim Tippen
/// setzen: Dann baut der Browser das Feld neu auf und verschluckt Buchstaben.
class NamedField extends StatelessWidget {
  final String name;
  final Widget child;
  const NamedField({super.key, required this.name, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(label: name, child: child);
}

/// Platzhalter wie `hintText`, aber stumm (sonst würde der Name doppelt gelesen).
class QuietHint extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const QuietHint(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge!.copyWith(color: theme.colorScheme.onSurfaceVariant).merge(style),
      ),
    );
  }
}

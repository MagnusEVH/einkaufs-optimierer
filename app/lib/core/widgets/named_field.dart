// app/lib/core/widgets/named_field.dart

import 'package:flutter/material.dart';

/// Textfeld ohne sichtbares Label: Der Platzhalter verschwindet beim Tippen,
/// damit auch der Name für VoiceOver/TalkBack. Dann springt [name] ein.
/// Solange der Platzhalter sichtbar ist, nicht, sonst wird er doppelt gelesen.
class NamedField extends StatelessWidget {
  final String name;
  final TextEditingController controller;
  final Widget child;
  const NamedField({super.key, required this.name, required this.controller, required this.child});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (_, child) => Semantics(label: controller.text.isEmpty ? null : name, child: child),
        child: child,
      );
}

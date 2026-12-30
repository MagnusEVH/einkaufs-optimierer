// app/lib/features/shopping_list/list_header.dart
//
// Marinefarbener Kopf der Einkaufsliste. Leer: große Begrüßung mit Korbster
// (scrollt mit). Gefüllt: schmaler Kopf mit kleinem Korb. Dazu das
// Eingabefeld, das beim Scrollen oben stehen bleibt.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/household_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/named_field.dart';
import '../../core/widgets/korbster_logo.dart';
import '../household/household_screen.dart';

/// Dauer des einmaligen Übergangs leer → gefüllt. Zurück geht es sofort.
Duration headerDuration(BuildContext context, {required bool compact}) =>
    compact && !MediaQuery.disableAnimationsOf(context) ? const Duration(milliseconds: 320) : Duration.zero;

class ListHeader extends StatelessWidget {
  final bool compact;

  /// Zählt hoch, sobald etwas in den Korb kommt: Der kleine Korb wippt einmal.
  final int drops;

  /// Freier Rand links und rechts auf breiten Bildschirmen.
  final double side;
  final List<Widget> actions;
  const ListHeader({
    super.key,
    required this.compact,
    required this.drops,
    required this.side,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final logoHeight = narrow ? 44.0 : 52.0;
    return Material(
      color: AppColors.primary,
      child: SafeArea(
        bottom: false,
        child: IconTheme.merge(
          data: const IconThemeData(color: AppColors.ivory),
          child: Padding(
            padding: EdgeInsets.fromLTRB(side - 2, 0, side - 8, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Row(children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: compact ? 1 : 0),
                  duration: headerDuration(context, compact: compact),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, child) => t == 0
                      ? const SizedBox.shrink()
                      : ClipRect(
                          child: Align(
                            alignment: Alignment.centerRight,
                            widthFactor: t,
                            child: Transform.scale(scale: 0.4 + 0.6 * t, child: child),
                          ),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _Hop(count: drops, child: KorbsterLogo(height: logoHeight, onMarine: true)),
                  ),
                ),
                const Expanded(child: _ListTitle()),
                ...actions,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Einmal kurz nachgeben, wenn [count] steigt.
class _Hop extends StatelessWidget {
  final int count;
  final Widget child;
  const _Hop({required this.count, required this.child});

  @override
  Widget build(BuildContext context) {
    if (count == 0 || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      builder: (context, t, child) => Transform.translate(offset: Offset(0, 16 * t * (1 - t)), child: child),
      child: child,
    );
  }
}

/// Titel mit Haushalt darunter, antippen zum Wechseln (wie `HouseholdTitle`, für marineblauen Grund).
class _ListTitle extends ConsumerWidget {
  const _ListTitle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(householdProvider);
    final current = state.current;
    final title = Semantics(
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text('Einkaufsliste', style: AppText.round.copyWith(fontSize: 20, height: 1.2, color: AppColors.ivory)),
      ),
    );
    // Ohne Konto keine Haushalte. Angemeldet ohne Haushalt: trotzdem antippbar
    if (!ref.read(householdApiProvider).available || (current == null && state.loading)) {
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: title);
    }
    return InkWell(
      key: const Key('household_title'),
      borderRadius: AppRadius.medium,
      onTap: () => showHouseholdSheet(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              title,
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(
                    current?.name ?? 'Kein Haushalt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.25, color: AppColors.ivoryMuted),
                  ),
                ),
                const Icon(Icons.expand_more, size: 18, color: AppColors.ivoryMuted),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Begrüßung der leeren Liste. Klappt einmal zusammen, sobald etwas im Korb ist.
class ListHero extends StatelessWidget {
  final bool visible;
  const ListHero({super.key, required this.visible});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: visible ? 1 : 0),
        duration: headerDuration(context, compact: !visible),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => t == 0
            ? const SizedBox.shrink()
            : ColoredBox(
                color: AppColors.primary,
                child: ClipRect(
                  child: Align(alignment: Alignment.bottomCenter, heightFactor: t, child: Opacity(opacity: t, child: child)),
                ),
              ),
        child: LayoutBuilder(builder: (context, c) {
          // Entworfen für 390 Punkte Breite, darunter und darüber im selben Verhältnis
          final f = (c.maxWidth / 390).clamp(0.6, 1.15);
          // Ganze Punkte, sonst bleibt zum Eingabefeld eine helle Haarlinie
          return Center(
            heightFactor: 1,
            child: SizedBox(
              width: c.maxWidth.clamp(0, 560),
              height: (192 * f).roundToDouble(),
              child: Stack(children: [
                Positioned(
                  right: 20 * f + 37 * f,
                  bottom: 0,
                  child: Container(
                    width: 130 * f,
                    height: 13 * f,
                    decoration: BoxDecoration(
                      color: AppColors.marineShade,
                      borderRadius: BorderRadius.all(Radius.elliptical(65 * f, 6.5 * f)),
                    ),
                  ),
                ),
                Positioned(right: 20 * f, top: 4 * f, child: KorbsterLogo(height: 182 * f, onMarine: true)),
                Positioned(
                  left: 22,
                  top: 14 * f,
                  width: 156 * f,
                  height: 130 * f,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: Semantics(
                      header: true,
                      label: 'Was darf in den Korb?',
                      excludeSemantics: true,
                      child: Text(
                        'Was darf\nin den\nKorb?',
                        textScaler: TextScaler.noScaling,
                        style: AppText.round.copyWith(
                          fontSize: 38 * f,
                          height: 41 / 38,
                          letterSpacing: -0.3,
                          color: AppColors.ivory,
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          );
        }),
      );
}

/// Eingabefeld in Korbform, halb auf dem Kopf, halb auf der Liste.
class ListInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final double side;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  static const _name = 'Was brauchst du?';

  const ListInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.side,
    required this.onChanged,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onSubmitted: (_) => onSubmit(),
      textInputAction: TextInputAction.done,
      style: const TextStyle(fontSize: 17, letterSpacing: 0, color: AppColors.primary),
      decoration: const InputDecoration(
        hintText: _name,
        hintStyle: TextStyle(fontSize: 17, letterSpacing: 0, color: AppColors.slate),
        filled: false,
        border: InputBorder.none,
        contentPadding: EdgeInsets.fromLTRB(20, 16, 4, 16),
      ),
    );
    return Stack(children: [
      // Unten durchscheinend: Die Liste verschwindet weich unter dem Feld
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.85, 1],
              colors: [AppColors.paper, AppColors.paper, AppColors.paper.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
      const Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 30,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(side, 0, side, 10),
        child: ListenableBuilder(
          listenable: focusNode,
          builder: (context, child) => Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.basket(26, top: 12),
              boxShadow: const [BoxShadow(color: AppColors.marineLine, offset: Offset(0, 6), blurRadius: 12, spreadRadius: -4)],
            ),
            // Obenauf und nach innen: verschiebt nichts und wird oben nicht abgeschnitten
            foregroundDecoration: BoxDecoration(
              borderRadius: AppRadius.basket(26, top: 12),
              border: Border.all(
                color: focusNode.hasFocus ? AppColors.bordeaux : AppColors.marineLine,
                width: focusNode.hasFocus ? 2 : 1,
              ),
            ),
            child: child,
          ),
          child: Row(children: [
            Expanded(child: NamedField(name: _name, controller: controller, child: field)),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IconButton(
                key: const Key('add_item'),
                tooltip: 'Hinzufügen',
                icon: const Icon(Icons.add_rounded, size: 26),
                style: IconButton.styleFrom(
                  fixedSize: const Size(44, 44),
                  minimumSize: const Size(44, 44),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.ivory,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.basket(20, top: 8)),
                ),
                // Ohne Text führt der Knopf ins Feld
                onPressed: () => controller.text.trim().isEmpty ? focusNode.requestFocus() : onSubmit(),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

import 'dart:math' as math;

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Children side by side at equal width and height.
Widget _equalRow(List<Widget> children) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s,
    children: [for (final c in children) Expanded(child: c)],
  ),
);

/// Tag buttons in ascending order. Five or more wrap 3 + 2 when narrow.
class SignedChoiceBar extends StatelessWidget {
  const SignedChoiceBar({
    super.key,
    required this.values,
    required this.onChosen,
    this.captions = const {},
    this.minHeight = 56,
  });
  final List<int> values;
  final ValueChanged<int>? onChosen;
  final Map<int, String> captions; // value -> '2 to 6'
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final sorted = [...values]..sort();
    final scaler = MediaQuery.textScalerOf(context);
    final least = captions.isEmpty
        ? math.max(48.0, scaler.scale(20) * 1.5 + 8)
        : math.max(88.0, scaler.scale(13) * 5 + 16);
    return LayoutBuilder(
      builder: (context, box) {
        final n = sorted.length;
        final oneRow = n < 5 || n * least + (n - 1) * Space.s <= box.maxWidth;
        final first = oneRow ? n : (n / 2).ceil();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s,
          children: [
            if (n > 0)
              _equalRow([
                for (final v in sorted.take(first)) _button(context, v),
              ]),
            if (first < n)
              _equalRow([
                for (final v in sorted.skip(first)) _button(context, v),
              ]),
          ],
        );
      },
    );
  }

  Widget _button(BuildContext context, int v) {
    final (fill, ink) = AceColors.of(context).forValue(v);
    final text = Theme.of(context).textTheme;
    final onChosen = this.onChosen;
    return FilledButton(
      style:
          FilledButton.styleFrom(
            minimumSize: Size(48, minHeight),
            padding: const EdgeInsets.all(Space.xs),
            backgroundColor: fill,
            foregroundColor: ink,
            disabledBackgroundColor: fill,
            disabledForegroundColor: ink.withValues(alpha: 0.7),
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (s) => BorderSide(
                color: s.contains(WidgetState.disabled)
                    ? ink.withValues(alpha: 0.3)
                    : ink,
                width: s.contains(WidgetState.focused) ? 3 : 1.5,
              ),
            ),
          ),
      onPressed: onChosen == null ? null : () => onChosen(v),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              signed(v),
              semanticsLabel: spokenSigned(v),
              maxLines: 1,
              style: text.titleLarge!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (captions[v] case final caption?)
            Text(caption, textAlign: TextAlign.center, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// Hit and Stand filled, the rest outlined. Positions never move.
class ActionPad extends StatelessWidget {
  const ActionPad({
    super.key,
    required this.enabled,
    required this.onAction,
    this.showSurrender = true,
    this.onTable = false,
    this.column = false,
  });
  final Set<PlayerAction> enabled;
  final ValueChanged<PlayerAction> onAction;
  final bool showSurrender, onTable, column;

  @override
  Widget build(BuildContext context) {
    final first = [
      _button(context, PlayerAction.hit),
      _button(context, PlayerAction.stand),
    ];
    final second = [
      _button(context, PlayerAction.doubleDown),
      _button(context, PlayerAction.split),
    ];
    final surrender = [
      if (showSurrender) _button(context, PlayerAction.surrender),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s,
      children: [
        if (column) ...[
          ...first,
          ...second,
          ...surrender,
        ] else ...[
          _equalRow(first),
          if (largeText(context)) ...[
            _equalRow(second),
            ...surrender,
          ] else
            _equalRow([...second, ...surrender]),
        ],
      ],
    );
  }

  Widget _button(BuildContext context, PlayerAction a) {
    final onPressed = enabled.contains(a) ? () => onAction(a) : null;
    const padding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    );
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(a.label, maxLines: 1, softWrap: false),
    );
    return switch (a) {
      PlayerAction.hit || PlayerAction.stand => FilledButton(
        style: (onTable ? tableFilledStyle(context) : const ButtonStyle())
            .copyWith(padding: padding),
        onPressed: onPressed,
        child: label,
      ),
      _ => OutlinedButton(
        style: (onTable ? tableOutlinedStyle(context) : const ButtonStyle())
            .copyWith(padding: padding),
        onPressed: onPressed,
        child: label,
      ),
    };
  }
}

/// Vertical list of tappable options. After answering, marks right and wrong.
class OptionList extends StatelessWidget {
  const OptionList({
    super.key,
    required this.options,
    required this.onChosen,
    this.chosen,
    this.correct,
  });
  final List<String> options;
  final ValueChanged<int>? onChosen;
  final int? chosen, correct; // set correct only once answered

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s,
    children: [
      for (final (i, option) in options.indexed) _option(context, i, option),
    ],
  );

  Widget _option(BuildContext context, int i, String option) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final c = AceColors.of(context);
    final onChosen = this.onChosen;
    final picked = i == chosen;
    final (Color, Color, IconData, String)? mark = switch (correct) {
      null => null,
      final correct when i == correct => (
        c.rightContainer,
        c.onRightContainer,
        Icons.check_circle_outline,
        'Right',
      ),
      _ when picked => (
        c.wrongContainer,
        c.onWrongContainer,
        Icons.highlight_off,
        'Not quite',
      ),
      _ => null,
    };
    final (fill, ink) = switch (mark) {
      (final fill, final ink, _, _) => (fill, ink),
      null when picked => (scheme.primaryContainer, scheme.onPrimaryContainer),
      null => (null, scheme.onSurface),
    };
    return MergeSemantics(
      child: Semantics(
        selected: picked,
        inMutuallyExclusiveGroup: true,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.l,
              vertical: Space.m,
            ),
            alignment: Alignment.centerLeft,
            backgroundColor: fill,
            disabledBackgroundColor: fill,
            foregroundColor: ink,
            disabledForegroundColor: ink,
          ),
          onPressed: onChosen == null ? null : () => onChosen(i),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option,
                      semanticsLabel: spokenText(option),
                      style: text.bodyLarge,
                    ),
                    if (mark case (_, _, _, final word))
                      Text(word, style: text.labelMedium),
                  ],
                ),
              ),
              if (mark case (_, _, final icon, _)) ...[
                const SizedBox(width: Space.s),
                Icon(icon, size: 24, color: ink),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

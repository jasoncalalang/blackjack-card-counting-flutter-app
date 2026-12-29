import 'package:material_ui/material_ui.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/theme.dart';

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
    // STUB(shared-widgets): plain placeholder.
    final colours = AceColors.of(context);
    final onChosen = this.onChosen;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        for (final v in values)
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: Size(56, minHeight),
              backgroundColor: colours.forValue(v).$1,
              foregroundColor: colours.forValue(v).$2,
            ),
            onPressed: onChosen == null ? null : () => onChosen(v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(signed(v), semanticsLabel: spokenSigned(v)),
                if (captions[v] case final caption?) Text(caption),
              ],
            ),
          ),
      ],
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
    // STUB(shared-widgets): plain placeholder.
    Widget button(PlayerAction a) {
      final onPressed = enabled.contains(a) ? () => onAction(a) : null;
      return switch (a) {
        PlayerAction.hit || PlayerAction.stand => FilledButton(
          style: onTable ? tableFilledStyle(context) : null,
          onPressed: onPressed,
          child: Text(a.label),
        ),
        _ => OutlinedButton(
          style: onTable ? tableOutlinedStyle(context) : null,
          onPressed: onPressed,
          child: Text(a.label),
        ),
      };
    }

    return Wrap(
      direction: column ? Axis.vertical : Axis.horizontal,
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        for (final a in PlayerAction.values)
          if (showSurrender || a != PlayerAction.surrender) button(a),
      ],
    );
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
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final onChosen = this.onChosen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, option) in options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: OutlinedButton(
              onPressed: onChosen == null ? null : () => onChosen(i),
              child: Row(
                children: [
                  Expanded(child: Text(option)),
                  if (i == correct)
                    const Icon(Icons.check, semanticLabel: 'Right')
                  else if (correct != null && i == chosen)
                    const Icon(Icons.close, semanticLabel: 'Not quite'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

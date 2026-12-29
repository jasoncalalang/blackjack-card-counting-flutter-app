import 'package:ace_count/core/counting.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only. hidden: bead parked at centre with an eye-off icon, no value
/// anywhere, semantics '<label>, hidden'.
class CountRail extends StatelessWidget {
  const CountRail({
    super.key,
    required this.value,
    required this.label,
    this.hidden = false,
    this.onTable = false,
    this.start,
  });
  final int value;
  final String label;
  final bool hidden, onTable;
  final int? start; // KO: ring at the starting count and a tick at +4
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final colour = onTable ? AceColors.of(context).onTable : null;
    if (hidden) {
      return Semantics(
        label: '$label, hidden',
        excludeSemantics: true,
        child: Icon(Icons.visibility_off_outlined, color: colour),
      );
    }
    return Semantics(
      label: label,
      value: spokenSigned(value),
      excludeSemantics: true,
      child: Text(
        signed(value),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium!.copyWith(color: colour),
      ),
    );
  }
}

/// Answerable: drag or tap, always with 48x48 minus and plus buttons.
/// Slider semantics, arrow keys.
class AnswerRail extends StatelessWidget {
  const AnswerRail({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.min = -20,
    this.max = 20,
    this.onTable = false,
  });
  final int value, min, max;
  final ValueChanged<int>? onChanged; // null: locked
  final String label;
  final bool onTable;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final onChanged = this.onChanged;
    final colour = onTable ? AceColors.of(context).onTable : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: '$label, one less',
          color: colour,
          onPressed: onChanged == null || value <= min
              ? null
              : () => onChanged(value - 1),
          icon: const Icon(Icons.remove),
        ),
        Flexible(
          child: CountRail(value: value, label: label, onTable: onTable),
        ),
        IconButton(
          tooltip: '$label, one more',
          color: colour,
          onPressed: onChanged == null || value >= max
              ? null
              : () => onChanged(value + 1),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Half-deck stepper.
class DeckStepper extends StatelessWidget {
  const DeckStepper({
    super.key,
    required this.decks,
    required this.onChanged,
    this.min = 0.5,
    required this.max,
    this.label = 'Decks left',
  });
  final double decks, min, max;
  final ValueChanged<double>? onChanged;
  final String label;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final onChanged = this.onChanged;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: '$label, half a deck less',
          onPressed: onChanged == null || decks <= min
              ? null
              : () => onChanged(decks - 0.5),
          icon: const Icon(Icons.remove),
        ),
        Flexible(child: Text('$label: ${formatDecks(decks)}')),
        IconButton(
          tooltip: '$label, half a deck more',
          onPressed: onChanged == null || decks >= max
              ? null
              : () => onChanged(decks + 0.5),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Discard tray drawing. Semantics state the decks in the tray in words.
class DeckTray extends StatelessWidget {
  const DeckTray({
    super.key,
    required this.totalDecks,
    required this.decksInTray,
    this.labelled = true,
    this.onTable = false,
  });
  final int totalDecks;
  final double decksInTray;
  final bool labelled, onTable;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    final c = AceColors.of(context);
    return Semantics(
      label: 'Discard tray, about ${formatDecks(decksInTray)} decks',
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        width: 72,
        height: 120,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: onTable ? c.tableLine : c.cardEdge),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.bottomCenter,
            heightFactor: (decksInTray / totalDecks).clamp(0, 1),
            child: ColoredBox(color: c.cardBack),
          ),
        ),
      ),
    );
  }
}

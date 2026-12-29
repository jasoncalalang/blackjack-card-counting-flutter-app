import 'package:material_ui/material_ui.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';

/// Chart from chartCode(). Sizing and scrolling: UX 8.9.
class StrategyGrid extends StatelessWidget {
  const StrategyGrid({
    super.key,
    required this.table,
    required this.rules,
    this.onTap,
    this.highlight,
    this.marks = const {},
  });
  final ChartTable table;
  final GameRules rules;
  final void Function(int row, int up)? onTap;
  final ({int row, int up})? highlight;
  final Map<({int row, int up}), bool> marks; // answered cells: right or wrong
  @override
  Widget build(BuildContext context) =>
      // STUB(shared-widgets): plain placeholder.
      const SizedBox(height: 48, child: Placeholder());
}

class StrategyLegend extends StatelessWidget {
  const StrategyLegend({super.key, required this.rules});
  final GameRules rules;
  @override
  Widget build(BuildContext context) =>
      // STUB(shared-widgets): plain placeholder.
      const SizedBox.shrink();
}

class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.endLabel,
    required this.semanticLabel,
  });
  final List<double> values; // 0..1
  final String endLabel, semanticLabel;
  @override
  Widget build(BuildContext context) =>
      // STUB(shared-widgets): plain placeholder.
      Semantics(
        label: semanticLabel,
        excludeSemantics: true,
        child: Text(endLabel),
      );
}

/// Horizontal labelled bars, no axis.
class BarList extends StatelessWidget {
  const BarList({super.key, required this.bars});
  final List<({String label, double value, String text})> bars;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final bar in bars) Text('${bar.label}: ${bar.text}')],
    );
  }
}

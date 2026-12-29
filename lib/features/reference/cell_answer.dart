import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

typedef ChartCell = ({ChartTable table, int row, int up});

/// The chart cell a `cellKey` names, or null when the chart has no such cell.
ChartCell? parseCell(String? key) {
  final m = RegExp(r'^([hsp])(\d{1,2})v(\d{1,2})$').firstMatch(key ?? '');
  if (m == null) return null;
  final table = switch (m[1]) {
    'h' => ChartTable.hard,
    's' => ChartTable.soft,
    _ => ChartTable.pair,
  };
  final row = int.parse(m[2]!), up = int.parse(m[3]!);
  if (!chartRows(table).contains(row) || up < 2 || up > 11) return null;
  return (table: table, row: row, up: up);
}

/// 'Hard 16', 'Soft 18' or 'Pair of 8s'.
String handName(ChartTable table, int row) =>
    describeCell(table, row, 2).split(' against ').first;

String sentence(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Two cards that make the hand of a chart row.
BlackjackHand exampleHand(ChartTable table, int row) {
  final (a, b) = switch (table) {
    ChartTable.hard => row > 11 ? (10, row - 10) : (row - 2, 2),
    ChartTable.soft => (11, row - 11),
    ChartTable.pair => (row, row),
  };
  Rank rank(int value) => Rank.values.firstWhere((r) => r.value == value);
  return BlackjackHand([
    PlayingCard(rank(a), Suit.spades),
    PlayingCard(rank(b), Suit.hearts),
  ]);
}

/// 'Stand at true +4 or higher. Below that, hit.'
String deviationRule(Deviation d, {required bool h17}) =>
    '${d.atOrAbove.label} at true ${signed(d.index(h17: h17)!)} or higher. '
    'Below that, ${d.below.label.toLowerCase()}.';

/// The Hi-Lo index plays that apply to a cell, one sentence each.
List<String> cellDeviations(ChartCell cell, GameRules rules) {
  final hand = exampleHand(cell.table, cell.row);
  final legal = openingActions(hand, rules);
  final splits =
      basicAction(hand.key, cell.up, legal, rules) == PlayerAction.split;
  // Soft hands and pairs that are split never use a hard-total index.
  if (hand.isSoft || splits) return const [];
  bool applies(Deviation d) =>
      d.total == hand.total &&
      d.up == cell.up &&
      (d.pair == null || d.pair == hand.pairValue) &&
      d.index(h17: rules.hitSoft17) != null;
  final surrenders = rules.lateSurrender
      ? fab4.where(applies).toList()
      : const <Deviation>[];
  final surrenderFirst =
      surrenders.isNotEmpty ||
      basicAction(hand.key, cell.up, legal, rules) == PlayerAction.surrender;
  return [
    for (final d in surrenders) deviationRule(d, h17: rules.hitSoft17),
    for (final d in illustrious18Plays.where(applies))
      '${surrenderFirst ? 'If you cannot surrender: ' : ''}'
          '${deviationRule(d, h17: rules.hitSoft17)}',
  ];
}

/// The play for one cell in words: action, reason and any index play.
class CellAnswer extends StatelessWidget {
  const CellAnswer({super.key, required this.cell, required this.rules});
  final ChartCell cell;
  final GameRules rules;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (:table, :row, :up) = cell;
    final hand = exampleHand(table, row);
    final advice = StrategyAdvisor(rules).advise(
      hand: hand,
      dealerUp: Rank.values.firstWhere((r) => r.value == up),
      legal: openingActions(hand, rules),
    );
    final counted = cellDeviations(cell, rules);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${sentence(describeCode(chartCode(table, row, up, rules)))}.',
          style: text.titleMedium,
        ),
        const SizedBox(height: Space.xs),
        Text(advice.reason),
        if (counted.isNotEmpty) ...[
          const SizedBox(height: Space.m),
          Text('With a Hi-Lo count', style: text.titleSmall),
          for (final line in counted)
            Text(line, semanticsLabel: spokenText(line)),
        ],
      ],
    );
  }
}

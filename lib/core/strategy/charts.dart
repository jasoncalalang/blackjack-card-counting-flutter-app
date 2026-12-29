import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';

enum PlayerAction {
  hit('Hit'),
  stand('Stand'),
  doubleDown('Double'),
  split('Split'),
  surrender('Surrender');

  const PlayerAction(this.label);
  final String label;
}

enum ChartTable { hard, soft, pair }

/// Rows in display order: hard 5..18, soft 13..20, pairs 2..11 (11 = aces).
List<int> chartRows(ChartTable table) => switch (table) {
  ChartTable.hard => [for (var i = 5; i <= 18; i++) i],
  ChartTable.soft => [for (var i = 13; i <= 20; i++) i],
  ChartTable.pair => [for (var i = 2; i <= 11; i++) i],
};

/// Code to show for these rules: H S D Ds P Rh Rs Rp. DAS, H17 and surrender
/// are already applied. [up] is 2..11.
String chartCode(ChartTable table, int row, int up, GameRules rules) =>
    throw UnimplementedError();

/// 'Hard 16 against 10' and 'surrender, otherwise hit'.
String describeCell(ChartTable table, int row, int up) =>
    throw UnimplementedError();
String describeCode(String code) => throw UnimplementedError();

/// The first two cards' legal plays under [rules]; ignores bankroll.
Set<PlayerAction> openingActions(BlackjackHand hand, GameRules rules) =>
    throw UnimplementedError();
PlayerAction basicAction(
  HandKey key,
  int up,
  Set<PlayerAction> legal,
  GameRules rules,
) => throw UnimplementedError();

/// Stable id for statistics: 'h16v10', 's18v11', 'p8v10'. Pairs that cannot
/// be split now use their total.
String cellKey(HandKey key, int up, Set<PlayerAction> legal) =>
    throw UnimplementedError();
String describeCellKey(String key) => throw UnimplementedError(); // '16 against 10'; unknown text is returned unchanged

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

/// How a row is labelled: '16', 'A,7' or '8,8'.
String rowName(ChartTable table, int row) => switch (table) {
  ChartTable.hard => row == 18 ? '18+' : '$row',
  ChartTable.soft => 'A,${row - 11}',
  ChartTable.pair => row == 11 ? 'A,A' : '$row,$row',
};

/// Rows in display order: hard 5..18, soft 13..20, pairs 2..11 (11 = aces).
List<int> chartRows(ChartTable table) => switch (table) {
  ChartTable.hard => [for (var i = 5; i <= 18; i++) i],
  ChartTable.soft => [for (var i = 13; i <= 20; i++) i],
  ChartTable.pair => [for (var i = 2; i <= 11; i++) i],
};

/// Multi-deck charts for a dealer who stands on soft 17 (S17) and peeks for
/// blackjack. One letter per dealer card, in the order 2 3 4 5 6 7 8 9 10 A:
///
/// H hit, S stand, D double else hit, E double else stand, P split,
/// Q split only with double after split, R surrender else hit,
/// Z surrender else stand, Y surrender else split, . play the total.
///
/// Every cell agrees with an expected value calculation for 4, 6 and 8 decks.
const Map<int, String> _hardS17 = {
  4: 'HHHHHHHHHH',
  5: 'HHHHHHHHHH',
  6: 'HHHHHHHHHH',
  7: 'HHHHHHHHHH',
  8: 'HHHHHHHHHH',
  9: 'HDDDDHHHHH',
  10: 'DDDDDDDDHH',
  11: 'DDDDDDDDDH',
  12: 'HHSSSHHHHH',
  13: 'SSSSSHHHHH',
  14: 'SSSSSHHHHH',
  15: 'SSSSSHHHRH',
  16: 'SSSSSHHRRR',
  17: 'SSSSSSSSSS',
  18: 'SSSSSSSSSS',
  19: 'SSSSSSSSSS',
  20: 'SSSSSSSSSS',
  21: 'SSSSSSSSSS',
};

const Map<int, String> _softS17 = {
  12: 'HHHHDHHHHH', // two aces that cannot be split
  13: 'HHHDDHHHHH',
  14: 'HHHDDHHHHH',
  15: 'HHDDDHHHHH',
  16: 'HHDDDHHHHH',
  17: 'HDDDDHHHHH',
  18: 'SEEEESSHHH',
  19: 'SSSSSSSSSS',
  20: 'SSSSSSSSSS',
  21: 'SSSSSSSSSS',
};

/// Key: the value of one card of the pair (11 = aces).
const Map<int, String> _pairS17 = {
  2: 'QQPPPP....',
  3: 'QQPPPP....',
  4: '...QQ.....',
  5: '..........',
  6: 'QPPPP.....',
  7: 'PPPPPP....',
  8: 'PPPPPPPPPP',
  9: 'PPPPP.PP..',
  10: '..........',
  11: 'PPPPPPPPPP',
};

/// The cells that change when the dealer hits soft 17 (H17).
const Map<(ChartTable, int, int), String> _h17Patch = {
  (ChartTable.hard, 11, 11): 'D',
  (ChartTable.hard, 15, 11): 'R',
  (ChartTable.hard, 17, 11): 'Z',
  (ChartTable.soft, 18, 2): 'E',
  (ChartTable.soft, 19, 6): 'E',
  (ChartTable.pair, 8, 11): 'Y',
};

String _cell(ChartTable table, int row, int up, GameRules rules) {
  if (rules.hitSoft17) {
    final patched = _h17Patch[(table, row, up)];
    if (patched != null) return patched;
  }
  final rows = switch (table) {
    ChartTable.hard => _hardS17,
    ChartTable.soft => _softS17,
    ChartTable.pair => _pairS17,
  };
  return rows[row]![up - 2];
}

/// Code to show for these rules: H S D Ds P Rh Rs Rp. DAS, H17 and surrender
/// are already applied. [up] is 2..11.
String chartCode(ChartTable table, int row, int up, GameRules rules) {
  final ls = rules.lateSurrender;
  final cell = _cell(table, row, up, rules);
  return switch (cell) {
    'E' => 'Ds',
    'Q' when rules.doubleAfterSplit => 'P',
    'R' => ls ? 'Rh' : 'H',
    'Z' => ls ? 'Rs' : 'S',
    'Y' => ls ? 'Rp' : 'P',
    'Q' || '.' => chartCode(ChartTable.hard, row * 2, up, rules),
    _ => cell,
  };
}

String _upName(int up) => up == 11 ? 'ace' : '$up';

/// 'Hard 16 against 10', 'Soft 18 against ace', 'Pair of 8s against 10'.
String describeCell(ChartTable table, int row, int up) {
  final hand = switch (table) {
    ChartTable.hard => 'Hard $row',
    ChartTable.soft => 'Soft $row',
    ChartTable.pair => row == 11 ? 'Pair of aces' : 'Pair of ${row}s',
  };
  return '$hand against ${_upName(up)}';
}

/// 'surrender, otherwise hit'. An unknown code is returned unchanged.
String describeCode(String code) => switch (code) {
  'H' => 'hit',
  'S' => 'stand',
  'D' => 'double, otherwise hit',
  'Ds' => 'double, otherwise stand',
  'P' => 'split',
  'Rh' => 'surrender, otherwise hit',
  'Rs' => 'surrender, otherwise stand',
  'Rp' => 'surrender, otherwise split',
  _ => code,
};

/// The first two cards' legal plays under [rules]; ignores bankroll.
///
/// A hand of any other size can only hit or stand. A finished hand (21 or
/// more, or a split ace that has its one card) can only stand.
Set<PlayerAction> openingActions(BlackjackHand hand, GameRules rules) {
  final twoCards = hand.cards.length == 2;
  final splitAce = hand.fromSplit && twoCards && hand.cards.first.rank.isAce;
  if (hand.total >= 21 || splitAce) return {PlayerAction.stand};
  return {
    PlayerAction.hit,
    PlayerAction.stand,
    if (twoCards && (!hand.fromSplit || rules.doubleAfterSplit))
      PlayerAction.doubleDown,
    if (hand.isPair) PlayerAction.split,
    if (twoCards && !hand.fromSplit && rules.lateSurrender)
      PlayerAction.surrender,
  };
}

/// Basic strategy for what can be done now. When the first choice is not in
/// [legal] (three cards, no chips left, four hands already), this gives the
/// next best play that is.
PlayerAction basicAction(
  HandKey key,
  int up,
  Set<PlayerAction> legal,
  GameRules rules,
) {
  final canSurrender = legal.contains(PlayerAction.surrender);
  final canDouble = legal.contains(PlayerAction.doubleDown);
  final pair = key.pair;
  if (pair != null && legal.contains(PlayerAction.split)) {
    final cell = _cell(ChartTable.pair, pair, up, rules);
    if (cell == 'Y' && canSurrender) return PlayerAction.surrender;
    if (cell == 'P' || cell == 'Y' || (cell == 'Q' && rules.doubleAfterSplit)) {
      return PlayerAction.split;
    }
  }
  final table = key.soft ? ChartTable.soft : ChartTable.hard;
  final total = key.total.clamp(key.soft ? 12 : 4, 21);
  final action = switch (_cell(table, total, up, rules)) {
    'S' => PlayerAction.stand,
    'D' => canDouble ? PlayerAction.doubleDown : PlayerAction.hit,
    'E' => canDouble ? PlayerAction.doubleDown : PlayerAction.stand,
    'R' => canSurrender ? PlayerAction.surrender : PlayerAction.hit,
    'Z' => canSurrender ? PlayerAction.surrender : PlayerAction.stand,
    _ => PlayerAction.hit,
  };
  // Only a finished hand cannot hit, and it can only stand.
  return legal.contains(action) ? action : PlayerAction.stand;
}

/// Stable id for statistics: 'h16v10', 's18v11', 'p8v10'. Pairs that cannot
/// be split now use their total.
String cellKey(HandKey key, int up, Set<PlayerAction> legal) {
  final pair = key.pair;
  if (pair != null && legal.contains(PlayerAction.split)) return 'p${pair}v$up';
  return '${key.soft ? 's' : 'h'}${key.total}v$up';
}

final _cellKeyPattern = RegExp(r'^([hsp])(\d{1,2})v(\d{1,2})$');

typedef ChartCell = ({ChartTable table, int row, int up});

/// The chart cell a [cellKey] names, or null when the chart has no such cell.
ChartCell? parseCell(String? key) {
  final match = _cellKeyPattern.firstMatch(key ?? '');
  if (match == null) return null;
  final table = switch (match[1]) {
    'h' => ChartTable.hard,
    's' => ChartTable.soft,
    _ => ChartTable.pair,
  };
  final row = int.parse(match[2]!), up = int.parse(match[3]!);
  if (!chartRows(table).contains(row) || up < 2 || up > 11) return null;
  return (table: table, row: row, up: up);
}

/// '16 against 10', 'Soft 18 against ace', 'Pair of 8s against 10'. Unknown
/// text is returned unchanged.
String describeCellKey(String key) {
  final match = _cellKeyPattern.firstMatch(key);
  if (match == null) return key;
  final row = int.parse(match[2]!), up = int.parse(match[3]!);
  final (table, low, high) = switch (match[1]) {
    'h' => (ChartTable.hard, 4, 21),
    's' => (ChartTable.soft, 12, 21),
    _ => (ChartTable.pair, 2, 11),
  };
  if (row < low || row > high || up < 2 || up > 11) return key;
  return table == ChartTable.hard
      ? '$row against ${_upName(up)}'
      : describeCell(table, row, up);
}

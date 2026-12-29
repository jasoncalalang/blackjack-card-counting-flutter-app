import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';

class DecisionProblem {
  const DecisionProblem({
    required this.hand,
    required this.dealerUp,
    required this.legal,
    this.running,
    this.decksLeft,
    this.trueCount,
    required this.advice,
    required this.cell,
    this.insurance = false,
    this.insuranceAnswer = false,
    this.entry,
  });
  final BlackjackHand hand;
  final PlayingCard dealerUp;
  final Set<PlayerAction> legal;
  final int? running, trueCount;
  final double? decksLeft;
  final PlayAdvice advice;
  final String cell; // cellKey
  final bool insurance, insuranceAnswer; // a yes/no insurance question

  /// The index play being tested, whichever side of the index the count is.
  /// Null for insurance and for plain basic strategy hands.
  final Deviation? entry;
}

/// Player total and dealer upcard of the plays in level 1, besides insurance.
const Set<(int total, int up)> starterDeviations = {
  (16, 10),
  (15, 10),
  (12, 3),
  (12, 2),
};

/// One square of the strategy charts and how it is drawn.
class _Cell {
  _Cell(
    this.table,
    this.row,
    this.up,
    this.values,
    this.obvious, {
    this.noChips = false,
  });
  final ChartTable table;
  final int row, up;

  /// Card values that make the hand, one list per combination.
  final List<List<int>> values;

  /// The answer matches every neighbouring square.
  final bool obvious;

  /// A pair counted by its total, because it cannot be split. It is asked as a
  /// hand with no chips left to match the bet, so it cannot be doubled either.
  final bool noChips;
  String get id => '${table.name[0]}${row}v$up';
  bool get trivial => table == ChartTable.hard && (row >= 18 || row <= 7);
}

class DecisionProblemGenerator {
  DecisionProblemGenerator(
    this._random, {
    required this._rules,
    double Function(String cell)? weakness,
  }) : _weakness = weakness ?? ((_) => 0.5);

  final Random _random;
  final GameRules _rules;
  final double Function(String cell) _weakness;

  static const _hitOrStand = {PlayerAction.hit, PlayerAction.stand};
  static const _insuranceId = 'insurance';

  late final List<_Cell> _cells = [
    for (final table in ChartTable.values)
      for (final row in chartRows(table))
        for (var up = 2; up <= 11; up++)
          _Cell(
            table,
            row,
            up,
            _twoCards(table, row),
            _isObvious(table, row, up),
          ),
  ];

  /// Hands off the charts that a round can still produce. Only for review.
  late final List<_Cell> _extraCells = [
    for (var up = 2; up <= 11; up++) ...[
      _Cell(ChartTable.hard, 19, up, _twoCards(ChartTable.hard, 19), true),
      for (final row in [20, 21])
        _Cell(ChartTable.hard, row, up, _threeCards(row), true),
      _Cell(ChartTable.soft, 21, up, [
        for (var v = 2; v <= 5; v++) [11, v, 10 - v],
      ], true),
      // No other two cards make these totals.
      for (final (table, row, card) in const [
        (ChartTable.hard, 4, 2),
        (ChartTable.soft, 12, 11),
      ])
        _Cell(
          table,
          row,
          up,
          [
            [card, card],
          ],
          true,
          noChips: true,
        ),
    ],
  ];

  String? _lastCell;
  String? _lastDeviation;
  final Map<String, int> _owed = {};

  /// [focus]: only these cell keys, for 'Hands to review'.
  ///
  /// Levels 1 to 3 keep to hard, soft and pair hands. Other levels mix the
  /// three evenly. Within that, 1 in 20 hands is trivial and 7 in 10 of the
  /// rest sit at an edge in the chart or were missed lately.
  DecisionProblem basic(DrillLevel level, {List<String> focus = const []}) {
    _lastDeviation = null;
    final wanted = focus.toSet();
    final review = [
      for (final c in [..._cells, ..._extraCells])
        if (wanted.contains(c.id)) c,
    ];
    final cell = review.isEmpty
        ? _pickCell(level.number)
        : _pickWeighted(_notLast(review), _cellWeight);
    return _basicProblem(cell);
  }

  /// Level 1 the first five, 2 the Illustrious 18, 3 the Fab 4, 4 and up every
  /// index play mixed evenly with ordinary hands. Level 5 gives the running
  /// count and decks left.
  DecisionProblem deviation(DrillLevel level) {
    final rules = deviationRules(level, _rules);
    final entries = _entries(level.number, rules);
    if (level.number >= 4 && _random.nextBool()) {
      return _ordinaryProblem(level, rules, entries);
    }
    final ids = [
      if (level.number != 3) _insuranceId,
      for (final e in entries) e.id,
    ];
    final id = _pickWeighted([
      for (final id in ids)
        if (id != _lastDeviation) id,
    ], (id) => (_owed[id] ?? 0) > 0 ? 3 : 1);
    _lastDeviation = id;
    if (id == _insuranceId) return _insuranceProblem(level, rules);
    return _indexProblem(level, rules, entries.firstWhere((e) => e.id == id));
  }

  /// Reports the answer to the last [deviation] problem. A missed play is
  /// drawn three times as often until it has been right twice.
  void recordDeviation(bool ok) {
    final id = _lastDeviation;
    if (id == null) return;
    _owed[id] = ok ? max(0, (_owed[id] ?? 0) - 1) : 2;
  }

  // Basic strategy.

  _Cell _pickCell(int level) {
    final table = switch (level) {
      1 => ChartTable.hard,
      2 => ChartTable.soft,
      3 => ChartTable.pair,
      _ => ChartTable.values[_random.nextInt(3)],
    };
    final trivial = <_Cell>[], obvious = <_Cell>[], telling = <_Cell>[];
    for (final c in _notLast(_cells.where((c) => c.table == table).toList())) {
      final missed = _weakness(c.id) > 0.5;
      (missed
              ? telling
              : c.trivial
              ? trivial
              : c.obvious
              ? obvious
              : telling)
          .add(c);
    }
    final group = trivial.isNotEmpty && _random.nextInt(20) == 0
        ? trivial
        : obvious.isNotEmpty && _random.nextInt(10) >= 7
        ? obvious
        : telling;
    return _pickWeighted(group, _cellWeight);
  }

  List<_Cell> _notLast(List<_Cell> cells) {
    final others = [
      for (final c in cells)
        if (c.id != _lastCell) c,
    ];
    return others.isEmpty ? cells : others;
  }

  /// 1/4 for a hand always right, 1 unseen, 4 for a hand always missed.
  double _cellWeight(_Cell c) =>
      pow(16, _weakness(c.id).clamp(0, 1)).toDouble() / 4;

  DecisionProblem _basicProblem(_Cell cell, {int? trueCount}) {
    _lastCell = cell.id;
    return _problem(
      _pick(cell.values),
      cell.up,
      _rules,
      trueCount: trueCount,
      noChips: cell.noChips,
    );
  }

  bool _isObvious(ChartTable table, int row, int up) {
    final rows = chartRows(table);
    final code = chartCode(table, row, up, _rules);
    return [(row - 1, up), (row + 1, up), (row, up - 1), (row, up + 1)].every(
      (n) =>
          !rows.contains(n.$1) ||
          n.$2 < 2 ||
          n.$2 > 11 ||
          chartCode(table, n.$1, n.$2, _rules) == code,
    );
  }

  // Deviations.

  List<Deviation> _entries(int level, GameRules rules) => [
    if (level != 3)
      for (final e in illustrious18Plays)
        if (level != 1 || starterDeviations.contains((e.total, e.up))) e,
    if (level == 3 || (level >= 4 && rules.lateSurrender)) ...fab4,
  ];

  DecisionProblem _ordinaryProblem(
    DrillLevel level,
    GameRules rules,
    List<Deviation> entries,
  ) {
    _lastDeviation = null;
    final tested = {
      for (final e in entries)
        e.pair == null ? 'h${e.total}v${e.up}' : 'p${e.pair}v${e.up}',
    };
    while (true) {
      final cell = _pickCell(4);
      if (tested.contains(cell.id)) continue;
      final problem = _basicProblem(cell, trueCount: _random.nextInt(11) - 4);
      if (problem.advice.deviation != null) continue;
      return _withCount(level, rules, problem);
    }
  }

  DecisionProblem _indexProblem(
    DrillLevel level,
    GameRules rules,
    Deviation entry,
  ) {
    final index = entry.index(h17: rules.hitSoft17);
    // With surrender legal, a two-card 16 or 15 would be given up instead.
    final threeCards =
        rules.lateSurrender &&
        entry.atOrAbove == PlayerAction.stand &&
        ((entry.total == 16 && entry.up >= 9) ||
            (entry.total == 15 && entry.up == 10));
    final values = entry.pair != null
        ? [entry.pair!, entry.pair!]
        : _pick(
            threeCards
                ? _threeCards(entry.total)
                : _twoCards(ChartTable.hard, entry.total),
          );
    // At exactly 0, hitting and standing 16 against 10 are both fine.
    final closeCall =
        entry.total == 16 &&
        entry.up == 10 &&
        entry.atOrAbove == PlayerAction.stand;
    final problem = _problem(
      values,
      entry.up,
      rules,
      trueCount: _countNear(index, skipIndex: closeCall),
      entry: entry,
    );
    return _withCount(level, rules, problem);
  }

  DecisionProblem _insuranceProblem(DrillLevel level, GameRules rules) {
    final cell = _pick([
      for (final c in _cells)
        if (c.up == 11) c,
    ]);
    final trueCount = _countNear(insuranceIndex);
    return _withCount(
      level,
      rules,
      _problem(
        _pick(cell.values),
        11,
        rules,
        trueCount: trueCount,
        insurance: true,
      ),
    );
  }

  /// Half the time just below or at [index], else up to four away.
  int _countNear(int index, {bool skipIndex = false}) {
    if (_random.nextBool()) {
      return _random.nextBool() ? index - 1 : index + (skipIndex ? 1 : 0);
    }
    return _pick([
      for (var t = index - 4; t <= index + 4; t++)
        if (t != index && t != index - 1 && t >= -6 && t <= 8) t,
    ]);
  }

  /// At level 5, replaces the true count with a count to work out.
  DecisionProblem _withCount(
    DrillLevel level,
    GameRules rules,
    DecisionProblem p,
  ) {
    if (level.number != 5) return p;
    final options = <double, List<int>>{};
    // With one deck in play, a few cards gone still reads as one deck left,
    // and half a deck alone would only ever give even counts.
    final oneDeck = rules.decks == 1;
    final most = oneDeck ? 1.0 : rules.decks - 0.5;
    for (var left = oneDeck ? 0.5 : 1.0; left <= most; left += 0.5) {
      // Keeps the count one that the cards already dealt could produce.
      final limit = oneDeck ? 8 : (4 + 8 * (rules.decks - left)).floor();
      final runs = [
        for (var r = -limit; r <= limit; r++)
          if (trueCount(running: r, cardsRemaining: cardsFromDecks(left)) ==
              p.trueCount)
            r,
      ];
      if (runs.isNotEmpty) options[left] = runs;
    }
    final left = _pick(options.keys.toList());
    return DecisionProblem(
      hand: p.hand,
      dealerUp: p.dealerUp,
      legal: p.legal,
      running: _pick(options[left]!),
      decksLeft: left,
      trueCount: p.trueCount,
      advice: p.advice,
      cell: p.cell,
      insurance: p.insurance,
      insuranceAnswer: p.insuranceAnswer,
      entry: p.entry,
    );
  }

  // Shared.

  DecisionProblem _problem(
    List<int> values,
    int up,
    GameRules rules, {
    int? trueCount,
    Deviation? entry,
    bool insurance = false,
    bool noChips = false,
  }) {
    final cards = _deal([
      up,
      ...[...values]..shuffle(_random),
    ]);
    final hand = BlackjackHand(cards.sublist(1));
    var legal = hand.cards.length == 2
        ? openingActions(hand, rules)
        : _hitOrStand;
    if (noChips) {
      legal = legal.difference(const {
        PlayerAction.doubleDown,
        PlayerAction.split,
      });
    }
    final advisor = StrategyAdvisor(rules);
    return DecisionProblem(
      hand: hand,
      dealerUp: cards.first,
      legal: legal,
      trueCount: trueCount,
      advice: advisor.advise(
        hand: hand,
        dealerUp: cards.first.rank,
        legal: legal,
        trueCount: trueCount,
      ),
      cell: cellKey(hand.key, up, legal),
      insurance: insurance,
      insuranceAnswer:
          insurance &&
          advisor.takeInsurance(
            system: CountingSystem.hiLo,
            trueCount: trueCount,
          ),
      entry: entry,
    );
  }

  /// Cards of these values, no card twice, so one deck could deal them.
  List<PlayingCard> _deal(List<int> values) {
    final dealt = <PlayingCard>[];
    for (final value in values) {
      dealt.add(
        _pick([
          for (final card in PlayingCard.deck())
            if (card.value == value && !dealt.contains(card)) card,
        ]),
      );
    }
    return dealt;
  }

  static List<List<int>> _twoCards(ChartTable table, int row) =>
      switch (table) {
        ChartTable.pair => [
          [row, row],
        ],
        ChartTable.soft => [
          [11, row - 11],
        ],
        ChartTable.hard => [
          for (var a = 2; a <= 10; a++)
            if (row - a > a && row - a <= 10) [a, row - a],
        ],
      };

  static List<List<int>> _threeCards(int total) => [
    for (var a = 2; a <= 10; a++)
      for (var b = a; b <= 10; b++)
        if (total - a - b >= b && total - a - b <= 10) [a, b, total - a - b],
  ];

  T _pick<T>(List<T> items) => items[_random.nextInt(items.length)];

  T _pickWeighted<T>(List<T> items, double Function(T item) weight) {
    final weights = [for (final i in items) weight(i)];
    var at = _random.nextDouble() * weights.fold<double>(0, (a, b) => a + b);
    for (final (i, w) in weights.indexed) {
      at -= w;
      if (at < 0) return items[i];
    }
    return items.last;
  }
}

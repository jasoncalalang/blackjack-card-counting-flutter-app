import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/decision_problems.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:flutter_test/flutter_test.dart';

const _runs = 2000;

const _ruleSets = [
  GameRules(),
  GameRules(hitSoft17: true, lateSurrender: true),
  GameRules(decks: 1, doubleAfterSplit: false, penetration: 0.6),
  GameRules(decks: 8, lateSurrender: true),
];

/// Published indices, S17 then H17: at or above, play the first action.
const _published = <String, (int?, int?, PlayerAction, PlayerAction)>{
  'h16v10': (0, 0, PlayerAction.stand, PlayerAction.hit),
  'h15v10': (4, 4, PlayerAction.stand, PlayerAction.hit),
  'p10v5': (5, 5, PlayerAction.split, PlayerAction.stand),
  'p10v6': (4, 4, PlayerAction.split, PlayerAction.stand),
  'h10v10': (4, 4, PlayerAction.doubleDown, PlayerAction.hit),
  'h12v3': (2, 2, PlayerAction.stand, PlayerAction.hit),
  'h12v2': (3, 3, PlayerAction.stand, PlayerAction.hit),
  'h11v11': (1, -1, PlayerAction.doubleDown, PlayerAction.hit),
  'h9v2': (1, 1, PlayerAction.doubleDown, PlayerAction.hit),
  'h10v11': (4, 3, PlayerAction.doubleDown, PlayerAction.hit),
  'h9v7': (3, 3, PlayerAction.doubleDown, PlayerAction.hit),
  'h16v9': (5, 5, PlayerAction.stand, PlayerAction.hit),
  'h13v2': (-1, -1, PlayerAction.stand, PlayerAction.hit),
  'h12v4': (0, 0, PlayerAction.stand, PlayerAction.hit),
  'h12v5': (-2, -2, PlayerAction.stand, PlayerAction.hit),
  'h12v6': (-1, -3, PlayerAction.stand, PlayerAction.hit),
  'h13v3': (-2, -2, PlayerAction.stand, PlayerAction.hit),
};
const _fab4 = <String, (int?, int?, PlayerAction, PlayerAction)>{
  'h14v10': (3, 3, PlayerAction.surrender, PlayerAction.hit),
  'h15v10': (0, 0, PlayerAction.surrender, PlayerAction.hit),
  'h15v9': (2, 2, PlayerAction.surrender, PlayerAction.hit),
  'h15v11': (1, -1, PlayerAction.surrender, PlayerAction.hit),
};

DrillLevel _basic(int n) => drillLevels[DrillId.basicStrategy]![n - 1];
DrillLevel _deviation(int n) => drillLevels[DrillId.deviations]![n - 1];

PlayerAction _fromCode(String code) => switch (code) {
  'H' => PlayerAction.hit,
  'S' => PlayerAction.stand,
  'D' || 'Ds' => PlayerAction.doubleDown,
  'P' => PlayerAction.split,
  _ => PlayerAction.surrender,
};

ChartTable _tableOf(String cell) =>
    ChartTable.values.firstWhere((t) => t.name[0] == cell[0]);

void _checkCards(DecisionProblem p) {
  final cards = [p.dealerUp, ...p.hand.cards];
  expect(cards.toSet(), hasLength(cards.length), reason: 'no card twice');
  expect(p.hand.isBlackjack, isFalse);
  expect(p.hand.isBust, isFalse);
  expect(p.legal, contains(p.advice.action));
  expect(p.advice.alsoFine, isEmpty, reason: 'one right answer');
}

void main() {
  group('basic', () {
    for (final rules in _ruleSets) {
      for (var n = 1; n <= 5; n++) {
        test('level $n answers match the chart, ${rules.summary}', () {
          final generator = DecisionProblemGenerator(Random(n), rules: rules);
          final counts = {for (final t in ChartTable.values) t: 0};
          var trivial = 0;
          String? last;
          for (var i = 0; i < _runs; i++) {
            final p = generator.basic(_basic(n));
            _checkCards(p);
            expect(p.trueCount, isNull);
            expect(p.cell, isNot(last));
            last = p.cell;
            final table = _tableOf(p.cell);
            counts[table] = counts[table]! + 1;
            final row = p.hand.pairValue ?? p.hand.total;
            final up = p.dealerUp.value;
            expect(p.cell, '${table.name[0]}${row}v$up');
            expect(
              p.advice.action,
              _fromCode(chartCode(table, row, up, rules)),
              reason: p.cell,
            );
            if (table == ChartTable.hard && (row >= 18 || row <= 7)) trivial++;
          }
          if (n <= 3) {
            expect(counts[ChartTable.values[n - 1]], _runs);
          } else {
            for (final c in counts.values) {
              expect(c / _runs, closeTo(1 / 3, 0.05));
            }
          }
          final hard = counts[ChartTable.hard]!;
          if (hard > 0) expect(trivial / hard, closeTo(0.05, 0.03));
        });
      }
    }

    test('a missed hand comes up more, a known one less', () {
      int seen(double Function(String) weakness) {
        final generator = DecisionProblemGenerator(
          Random(4),
          rules: const GameRules(),
          weakness: weakness,
        );
        return [for (var i = 0; i < _runs; i++) generator.basic(_basic(1)).cell]
            .where((c) => c == 'h16v10')
            .length;
      }

      final usual = seen((_) => 0.5);
      expect(seen((c) => c == 'h16v10' ? 1 : 0.5), greaterThan(usual * 2));
      expect(seen((c) => c == 'h16v10' ? 0 : 0.5), lessThan(usual / 2));
    });

    test('a missed trivial hand is no longer rare', () {
      final generator = DecisionProblemGenerator(
        Random(4),
        rules: const GameRules(),
        weakness: (c) => c == 'h18v2' ? 1 : 0.5,
      );
      final seen = [
        for (var i = 0; i < _runs; i++) generator.basic(_basic(1)).cell,
      ].where((c) => c == 'h18v2').length;
      expect(seen, greaterThan(_runs * 0.02));
    });

    test('focus asks only those hands, whatever the level', () {
      final generator = DecisionProblemGenerator(
        Random(1),
        rules: const GameRules(),
      );
      const focus = ['h16v10', 's18v9', 'p8v10', 'h19v6', 'h20v5', 's21v3'];
      final seen = <String>{};
      for (var i = 0; i < 300; i++) {
        final p = generator.basic(_basic(1), focus: focus);
        expect(p.hand.isBlackjack, isFalse);
        seen.add(p.cell);
      }
      expect(seen, focus.toSet());
    });

    test('every hand the table can note down can be reviewed', () {
      const plays = {PlayerAction.hit, PlayerAction.stand};
      const more = {...plays, PlayerAction.doubleDown, PlayerAction.split};
      final keys = {
        for (final a in PlayingCard.deck().take(13))
          for (final b in PlayingCard.deck().skip(13))
            for (final legal in [plays, more])
              for (var up = 2; up <= 11; up++)
                cellKey(BlackjackHand([a, b]).key, up, legal),
      };
      expect(keys, containsAll(['s12v6', 'h4v5', 'h20v10', 'p8v10']));
      for (final rules in _ruleSets) {
        final generator = DecisionProblemGenerator(Random(3), rules: rules);
        for (final key in keys) {
          expect(generator.basic(_basic(4), focus: [key]).cell, key);
        }
      }
    });

    test('a pair that cannot be split is asked without chips to do so', () {
      final generator = DecisionProblemGenerator(
        Random(1),
        rules: const GameRules(),
      );
      for (final (key, pair) in [('s12v6', 11), ('h4v5', 2)]) {
        final p = generator.basic(_basic(4), focus: [key]);
        expect(p.hand.pairValue, pair);
        expect(p.legal, {PlayerAction.hit, PlayerAction.stand});
        expect(p.advice.action, PlayerAction.hit);
      }
    });

    test('focus on one hand repeats it, and unknown hands are ignored', () {
      final generator = DecisionProblemGenerator(
        Random(1),
        rules: const GameRules(),
      );
      for (var i = 0; i < 20; i++) {
        expect(
          generator.basic(_basic(4), focus: ['h12v3', 'nonsense']).cell,
          'h12v3',
        );
      }
      expect(generator.basic(_basic(3), focus: ['x']).hand.isPair, isTrue);
    });

    test('the same seed gives the same run', () {
      List<String> run() {
        final g = DecisionProblemGenerator(Random(9), rules: const GameRules());
        return [
          for (var i = 0; i < 50; i++) g.basic(_basic(4)).hand.cards.join(' '),
        ];
      }

      expect(run(), run());
    });
  });

  group('deviation', () {
    for (final rules in _ruleSets) {
      for (var n = 1; n <= 5; n++) {
        test('level $n, ${rules.summary}', () {
          final generator = DecisionProblemGenerator(Random(n), rules: rules);
          final h17 = rules.hitSoft17;
          final surrender = rules.lateSurrender || n == 3;
          final sides = <String, Set<bool>>{};
          var ordinary = 0, boundary = 0, indexed = 0;
          for (var i = 0; i < _runs; i++) {
            final p = generator.deviation(_deviation(n));
            final count = p.trueCount!;
            _checkCards(p);
            expect(count, inInclusiveRange(-6, 8));
            if (n == 5) {
              // Recomputed without the core helper.
              expect((p.running! / p.decksLeft!).floor(), count);
              expect(p.decksLeft! % 0.5, 0);
              expect(
                p.decksLeft,
                inInclusiveRange(0.5, max(1, rules.decks - 0.5)),
              );
              expect(p.running!.abs(), lessThanOrEqualTo(4 + 8 * rules.decks));
            } else {
              expect(p.running, isNull);
              expect(p.decksLeft, isNull);
            }

            final int index;
            final bool above;
            final String id;
            if (p.insurance) {
              expect(p.dealerUp.rank.isAce, isTrue);
              expect(p.insuranceAnswer, count >= 3);
              (id, index, above) = ('insurance', 3, p.insuranceAnswer);
            } else if (p.entry case final entry?) {
              final give = entry.atOrAbove == PlayerAction.surrender;
              final (s17, h17Index, high, low) = (give
                  ? _fab4
                  : _published)[p.cell]!;
              index = (h17 ? h17Index : s17)!;
              above = count >= index;
              expect(
                p.advice.action,
                above ? high : low,
                reason: '${p.cell} at $count',
              );
              expect(p.cell == 'h16v10' && count == 0, isFalse);
              id = '$give ${p.cell}';
              final threeCards =
                  surrender &&
                  !give &&
                  {'h16v10', 'h16v9', 'h15v10'}.contains(p.cell);
              expect(p.hand.cards, hasLength(threeCards ? 3 : 2));
            } else {
              ordinary++;
              expect(p.advice.deviation, isNull);
              continue;
            }
            indexed++;
            if (count == index || count == index - 1) boundary++;
            sides.putIfAbsent(id, () => {}).add(above);
          }

          final illustrious = _published.length + 1;
          expect(
            sides,
            hasLength(switch (n) {
              1 => 5,
              2 => illustrious,
              3 => 4,
              _ => illustrious + (rules.lateSurrender ? 4 : 0),
            }),
          );
          for (final MapEntry(:key, :value) in sides.entries) {
            expect(value, {true, false}, reason: '$key on both sides');
          }
          expect(boundary / indexed, closeTo(0.5, 0.08));
          expect(ordinary / _runs, n >= 4 ? closeTo(0.5, 0.05) : 0);
        });
      }
    }

    test('level 3 plays with surrender even when the rules lack it', () {
      expect(
        deviationRules(_deviation(3), const GameRules()).lateSurrender,
        isTrue,
      );
      expect(
        deviationRules(_deviation(2), const GameRules()).lateSurrender,
        isFalse,
      );
    });

    test('a missed play returns more until it is right twice', () {
      int repeats({required bool miss}) {
        final g = DecisionProblemGenerator(Random(2), rules: const GameRules());
        var seen = 0;
        for (var i = 0; i < _runs; i++) {
          final p = g.deviation(_deviation(2));
          if (p.cell == 'h12v3') seen++;
          g.recordDeviation(!(miss && p.cell == 'h12v3'));
        }
        return seen;
      }

      expect(repeats(miss: true), greaterThan(repeats(miss: false) * 1.8));
    });
  });

  test('the count at level 5 uses the core rounding', () {
    final g = DecisionProblemGenerator(Random(3), rules: const GameRules());
    for (var i = 0; i < 200; i++) {
      final p = g.deviation(_deviation(5));
      expect(
        trueCount(
          running: p.running!,
          cardsRemaining: cardsFromDecks(p.decksLeft!),
        ),
        p.trueCount,
      );
    }
  });
}

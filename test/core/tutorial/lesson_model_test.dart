import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveStep', () {
    for (final (cards, pairs) in [
      (6, false),
      (8, false),
      (6, true),
      (8, true),
    ]) {
      test('$cards cards, pairs $pairs: stays in bounds over 1,000 seeds', () {
        final step = GeneratedCountStep(
          'x.q',
          'Count',
          cards: cards,
          pairs: pairs,
        );
        final seen = <String>{};
        for (var seed = 0; seed < 1000; seed++) {
          final made = resolveStep(step, Random(seed)) as CountStep;
          final all = PlayingCard.parseAll(made.groups.join(' '));
          final tags = all.map((c) => CountingSystem.hiLo.tag(c.rank));
          expect(made.id, 'x.q');
          expect(made.title, 'Count');
          expect(made.start, 0);
          expect(all, hasLength(cards));
          expect(all.toSet(), hasLength(cards), reason: 'one real deck');
          expect(tags, contains(1));
          expect(tags, contains(-1));
          expect(countAnswer(made), tags.reduce((a, b) => a + b));
          expect(countAnswer(made).abs(), lessThanOrEqualTo(6));
          expect(made.note, contains('is ${signed(countAnswer(made))}.'));
          expect(made.together, pairs);
          expect(made.groups, hasLength(pairs ? cards ~/ 2 : 1));
          if (pairs) {
            for (final g in made.groups) {
              expect(PlayingCard.parseAll(g), hasLength(2));
            }
          }
          seen.add(made.groups.join(' '));
        }
        expect(seen.length, greaterThan(950));
      });
    }

    test('tag pools give only their own ranks, and all of them', () {
      const expected = {
        TagPool.low: ({'2', '3', '4', '5', '6'}, 1),
        TagPool.neutral: ({'7', '8', '9'}, 0),
        TagPool.ace: ({'A'}, -1),
        TagPool.ten: ({'10', 'J', 'Q', 'K'}, -1),
      };
      for (final MapEntry(key: pool, value: (ranks, tag)) in expected.entries) {
        final seen = <String>{};
        for (var seed = 0; seed < 1000; seed++) {
          final made = resolveStep(
            GeneratedTagStep('x.t', 'Value', pool),
            Random(seed),
          ) as TagStep;
          final card = PlayingCard.parseAll(made.cards).single;
          expect(made.id, 'x.t');
          expect(made.system.tag(card.rank), tag);
          expect(made.note, contains(signed(tag)));
          seen.add(card.rank.label);
        }
        expect(seen, ranks);
      }
    });

    test('other steps come back unchanged', () {
      const step = CountStep('x.c', 'Count', ['2c']);
      expect(resolveStep(step, Random(1)), same(step));
    });
  });

  test('countAnswer uses the start, every group and the system', () {
    expect(countAnswer(const CountStep('a', '', ['2c 7d', 'Ks'], start: 3)), 3);
    expect(
      countAnswer(
        const CountStep(
          'a',
          '',
          ['7d 7h'],
          start: -4,
          system: CountingSystem.ko,
        ),
      ),
      -2,
    );
  });

  test('trueCountAnswer always floors', () {
    expect(trueCountAnswer(const TrueCountStep('a', '', -4, 3)), -2);
    expect(trueCountAnswer(const TrueCountStep('a', '', 7, 3.5)), 2);
    expect(trueCountAnswer(const TrueCountStep('a', '', -1, 5.5)), -1);
  });

  test('decisionAnswer follows the lesson table, with and without a count', () {
    expect(decisionAnswer(const DecisionCase('Ts 6h', 'Kd')), PlayerAction.hit);
    expect(
      decisionAnswer(const DecisionCase('Ts 6h', 'Kd', trueCount: 1)),
      PlayerAction.stand,
    );
    expect(
      decisionAnswer(const DecisionCase('6h 5c', 'As')),
      PlayerAction.hit,
      reason: 'S17',
    );
    expect(
      decisionAnswer(const DecisionCase('5h 3c 3d', '6s')),
      PlayerAction.hit,
      reason: 'three cards cannot double',
    );
  });

  test('insuranceAnswer starts at +3', () {
    expect(
      [for (var tc = 0; tc <= 5; tc++) insuranceAnswer(tc)],
      [false, false, false, true, true, true],
    );
  });

  test('betAnswer takes a true count or a running count with decks', () {
    expect(
      [
        for (final tc in [-2, 0, 1, 2, 3, 4, 5, 7])
          betAnswer(BetStep('a', '', trueCount: tc)),
      ],
      [1, 1, 1, 2, 4, 6, 8, 8],
    );
    expect(betAnswer(const BetStep('a', '', running: 12, decksLeft: 3)), 6);
  });
}

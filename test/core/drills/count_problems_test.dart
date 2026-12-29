import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/count_problems.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _runs = 2000;

/// Tags typed out again, so a mistake in the app's table shows up here.
const _tags = {
  CountingSystem.hiLo: [1, 1, 1, 1, 1, 0, 0, 0, -1, -1, -1, -1, -1],
  CountingSystem.ko: [1, 1, 1, 1, 1, 1, 0, 0, -1, -1, -1, -1, -1],
  CountingSystem.hiOptI: [0, 1, 1, 1, 1, 0, 0, 0, -1, -1, -1, -1, 0],
  CountingSystem.omegaII: [1, 1, 2, 2, 2, 1, 0, -1, -2, -2, -2, -2, 0],
  CountingSystem.zen: [1, 1, 2, 2, 2, 1, 0, 0, -2, -2, -2, -2, -1],
};

int _sum(CountingSystem system, Iterable<PlayingCard> cards) {
  var sum = 0;
  for (final c in cards) {
    sum += _tags[system]![c.rank.index];
  }
  return sum;
}

DrillLevel _level(DrillId id, int n) => drillLevels[id]![n - 1];

CountProblemGenerator _generator(
  int seed, {
  CountingSystem system = CountingSystem.hiLo,
  int decks = 6,
}) => CountProblemGenerator(Random(seed), system: system, decks: decks);

void main() {
  group('card flash', () {
    test('answers are the sum of the tags in every system and level', () {
      for (final system in CountingSystem.values) {
        final g = _generator(1, system: system);
        for (var i = 0; i < _runs; i++) {
          final level = _level(DrillId.cardFlash, i % 4 + 1);
          final p = g.flash(level);
          expect(p.cards, hasLength(level.perFlash));
          expect(p.cards.toSet(), hasLength(level.perFlash));
          expect(p.answer, _sum(system, p.cards));
        }
      }
    });

    test('the same card never comes twice in a row', () {
      final g = _generator(2);
      PlayingCard? last;
      for (var i = 0; i < _runs; i++) {
        final card = g.flash(_level(DrillId.cardFlash, 1)).cards.single;
        expect(card, isNot(last));
        last = card;
      }
    });

    double share(CountProblemGenerator g, int level, bool Function(Rank) of) {
      var hits = 0;
      for (var i = 0; i < 10000; i++) {
        final p = g.flash(_level(DrillId.cardFlash, level));
        if (of(p.cards.first.rank)) hits++;
      }
      return hits / 10000;
    }

    test('levels 1 and 2 spread values evenly, 3 and 4 as in a deck', () {
      for (final level in [1, 2]) {
        expect(share(_generator(3), level, (r) => r.isTen), closeTo(.1, .02));
      }
      for (final level in [3, 4]) {
        expect(
          share(_generator(3), level, (r) => r.isTen),
          closeTo(4 / 13, .02),
        );
      }
    });

    test('a missed rank comes 3 times as often until right twice', () {
      final g = _generator(4);
      double aces() => share(g, 3, (r) => r.isAce);
      g.recordFlash(Rank.ace, false);
      expect(aces(), closeTo(3 / 15, .02));
      g.recordFlash(Rank.ace, true);
      expect(aces(), closeTo(3 / 15, .02));
      g.recordFlash(Rank.ace, true);
      expect(aces(), closeTo(1 / 13, .02));
    });
  });

  group('running count', () {
    test('groups, start and answer agree in every system and level', () {
      for (final system in CountingSystem.values) {
        for (final decks in [1, 6]) {
          for (var n = 1; n <= 5; n++) {
            final level = _level(DrillId.runningCount, n);
            final g = _generator(n, system: system, decks: decks);
            for (var i = 0; i < _runs ~/ 10; i++) {
              final p = g.running(level);
              final cards = p.groups.expand((c) => c).toList();
              expect(cards, hasLength(level.cardsPerItem));
              expect(p.groups.every((c) => c.length == level.perFlash), isTrue);
              expect(p.answer, p.start + _sum(system, cards));
              if (g.startedNewShoe) {
                expect(
                  p.start,
                  system == CountingSystem.ko ? 4 - 4 * decks : 0,
                );
              }
            }
          }
        }
      }
    });

    test('levels 1 to 3 always start a new shoe', () {
      final g = _generator(5);
      for (var i = 0; i < 20; i++) {
        g.running(_level(DrillId.runningCount, i % 3 + 1));
        expect(g.startedNewShoe, isTrue);
      }
    });

    test('from level 4 the count and the shoe carry over', () {
      final g = _generator(6);
      final seen = <PlayingCard, int>{};
      int? last;
      var shoes = 0;
      for (var i = 0; i < _runs; i++) {
        final p = g.running(_level(DrillId.runningCount, 5));
        if (g.startedNewShoe) {
          shoes++;
          seen.clear();
        } else {
          expect(p.start, last);
        }
        for (final c in p.groups.expand((c) => c)) {
          seen[c] = (seen[c] ?? 0) + 1;
          expect(seen[c], lessThanOrEqualTo(6));
        }
        last = p.answer;
      }
      expect(shoes, _runs ~/ 8); // 8 rounds of 36 fit in 312 cards
    });

    test('two flashes in a row are never identical', () {
      final g = _generator(7, decks: 8);
      for (var i = 0; i < _runs; i++) {
        final groups = g
            .running(_level(DrillId.runningCount, i % 3 + 1))
            .groups;
        for (var k = 1; k < groups.length; k++) {
          expect(groups[k], isNot(equals(groups[k - 1])));
        }
      }
    });
  });

  test('countdown shows 51 different cards and hides the last', () {
    for (final system in CountingSystem.values) {
      final g = _generator(8, system: system);
      for (var i = 0; i < _runs ~/ 5; i++) {
        final p = g.countdown();
        expect(p.shown, hasLength(51));
        expect({...p.shown, p.hidden}, hasLength(52));
        expect(p.start, 0);
        expect(p.answer, _sum(system, p.shown));
        expect(
          p.answer,
          (system == CountingSystem.ko ? 4 : 0) - _sum(system, [p.hidden]),
        );
      }
    }
  });

  group('true count', () {
    test('every level keeps its promise and the bounds', () {
      for (final decks in [1, 2, 4, 6, 8]) {
        final g = _generator(9, decks: decks);
        final negatives = <int, int>{};
        for (var i = 0; i < _runs; i++) {
          final n = i % 5 + 1;
          final p = g.trueCount(_level(DrillId.trueCount, n));
          final exact = p.running / p.decksLeft;
          expect(p.running, inInclusiveRange(-12, 18));
          expect(p.running, isNot(0));
          expect(p.totalDecks, decks < 4 ? 6 : decks);
          expect(p.decksLeft, inInclusiveRange(0.5, p.totalDecks - 0.5));
          expect(p.decksLeft * 2 % 1, 0);
          expect(p.answer(TrueCountRounding.floor), exact.floor());
          expect(p.answer(TrueCountRounding.truncate), exact.truncate());
          expect(exact.floor(), inInclusiveRange(-6, 8));
          final whole = p.decksLeft % 1 == 0;
          if (n <= 3) expect(whole, isTrue);
          if (n == 4) expect(whole, isFalse);
          if (n == 1) expect(exact % 1, 0);
          if (n == 2) expect(exact % 1, isNot(0));
          if (n <= 2) expect(p.running, isPositive);
          if (p.running < 0) negatives[n] = (negatives[n] ?? 0) + 1;
        }
        for (final n in [3, 4, 5]) {
          expect(negatives[n], inInclusiveRange(140, 260));
        }
      }
    });

    test('an estimate replaces the real number of decks', () {
      const p = TrueCountProblem(running: 7, decksLeft: 3.5, totalDecks: 6);
      expect(p.answer(TrueCountRounding.floor), 2);
      expect(p.answer(TrueCountRounding.floor, estimate: 4), 1);
      const n = TrueCountProblem(running: -4, decksLeft: 3, totalDecks: 6);
      expect(n.answer(TrueCountRounding.floor), -2);
      expect(n.answer(TrueCountRounding.truncate), -1);
    });
  });
}

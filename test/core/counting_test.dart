import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tags for 2 3 4 5 6 7 8 9 10 J Q K A.
const tags = {
  CountingSystem.hiLo: [1, 1, 1, 1, 1, 0, 0, 0, -1, -1, -1, -1, -1],
  CountingSystem.ko: [1, 1, 1, 1, 1, 1, 0, 0, -1, -1, -1, -1, -1],
  CountingSystem.hiOptI: [0, 1, 1, 1, 1, 0, 0, 0, -1, -1, -1, -1, 0],
  CountingSystem.omegaII: [1, 1, 2, 2, 2, 1, 0, -1, -2, -2, -2, -2, 0],
  CountingSystem.zen: [1, 1, 2, 2, 2, 1, 0, 0, -2, -2, -2, -2, -1],
};

void main() {
  group('systems', () {
    for (final system in CountingSystem.values) {
      test('${system.label} has the published tag for every rank', () {
        expect([for (final r in Rank.values) system.tag(r)], tags[system]);
      });

      test('${system.label} full deck sum', () {
        final sum = PlayingCard.deck().fold(
          0,
          (s, c) => s + system.tag(c.rank),
        );
        expect(sum, system == CountingSystem.ko ? 4 : 0);
        expect(system.fullDeckSum, sum);
        expect(system.isBalanced, sum == 0);
        expect(system.usesTrueCount, sum == 0);
      });
    }

    test('distinct tags are ascending', () {
      expect(CountingSystem.hiLo.distinctTags, [-1, 0, 1]);
      expect(CountingSystem.ko.distinctTags, [-1, 0, 1]);
      expect(CountingSystem.hiOptI.distinctTags, [-1, 0, 1]);
      expect(CountingSystem.omegaII.distinctTags, [-2, -1, 0, 1, 2]);
      expect(CountingSystem.zen.distinctTags, [-2, -1, 0, 1, 2]);
    });

    test('level is the largest tag', () {
      for (final system in CountingSystem.values) {
        expect(system.level, system.distinctTags.last, reason: system.label);
      }
    });

    test('only KO starts away from zero', () {
      expect(
        [
          for (final d in [1, 2, 4, 6, 8])
            CountingSystem.ko.initialRunningCount(d),
        ],
        [0, -4, -12, -20, -28],
      );
      for (final system in CountingSystem.values.where((s) => s.isBalanced)) {
        expect(system.initialRunningCount(6), 0, reason: system.label);
      }
    });

    test('scale against Hi-Lo', () {
      expect(
        [for (final s in CountingSystem.values) s.hiLoScale],
        [1, 1, 0.9, 1.8, 1.8],
      );
    });
  });

  group('true count', () {
    // running, decks left, floor, truncate
    for (final (running, decks, floor, truncate) in [
      (0, 3.0, 0, 0),
      (6, 3.0, 2, 2),
      (7, 3.0, 2, 2),
      (-6, 3.0, -2, -2),
      (-4, 3.0, -2, -1),
      (-1, 6.0, -1, 0),
      (1, 6.0, 0, 0),
      (-7, 2.0, -4, -3),
      (5, 2.5, 2, 2),
      (-5, 2.5, -2, -2),
      (9, 4.5, 2, 2),
      (3, 0.5, 6, 6),
      (-3, 0.5, -6, -6),
      (-5, 1.5, -4, -3),
    ]) {
      test('$running over $decks decks', () {
        int count(TrueCountRounding rounding) => trueCount(
          running: running,
          cardsRemaining: cardsFromDecks(decks),
          rounding: rounding,
        );
        expect(count(TrueCountRounding.floor), floor);
        expect(count(TrueCountRounding.truncate), truncate);
      });
    }

    test('floor is the default', () {
      expect(trueCount(running: -4, cardsRemaining: 156), -2);
    });

    test('agrees with the definition for every running count and depth', () {
      for (var running = -30; running <= 30; running++) {
        for (var cards = 1; cards <= 416; cards++) {
          final floor = trueCount(running: running, cardsRemaining: cards);
          expect(floor * cards <= running * 52, isTrue);
          expect((floor + 1) * cards > running * 52, isTrue);
          final truncated = trueCount(
            running: running,
            cardsRemaining: cards,
            rounding: TrueCountRounding.truncate,
          );
          final mirrored = trueCount(
            running: running.abs(),
            cardsRemaining: cards,
          );
          expect(truncated, running < 0 ? -mirrored : mirrored);
        }
      }
    });

    test('decks are named in the singular up to one', () {
      expect(decksText(0.5), endsWith(' deck'));
      expect(decksText(1), '1 deck');
      expect(decksText(6), '6 decks');
    });

    test('one card or none left does not divide by zero', () {
      expect(trueCount(running: 1, cardsRemaining: 1), 52);
      expect(trueCount(running: -1, cardsRemaining: 0), -52);
      expect(trueCountExact(running: 1, cardsRemaining: 0), 52);
    });

    test('uses the deck estimate', () {
      // 170 cards: 3.27 decks, 3.5 by halves, 3 by wholes.
      int count(DeckEstimate estimate) =>
          trueCount(running: 10, cardsRemaining: 170, estimate: estimate);
      expect(count(DeckEstimate.exact), 3);
      expect(count(DeckEstimate.half), 2);
      expect(count(DeckEstimate.whole), 3);
    });

    test('unrounded value', () {
      expect(
        trueCountExact(running: -4, cardsRemaining: 156),
        closeTo(-1.333, 0.001),
      );
      expect(
        trueCountExact(
          running: 7,
          cardsRemaining: 170,
          estimate: DeckEstimate.half,
        ),
        2,
      );
    });
  });

  group('deck estimates', () {
    for (final (cards, exact, half, whole) in [
      (0, 1, 26, 52),
      (1, 1, 26, 52),
      (12, 12, 26, 52),
      (38, 38, 26, 52),
      (39, 39, 52, 52),
      (77, 77, 78, 52),
      (78, 78, 78, 104),
      (170, 170, 182, 156),
      (312, 312, 312, 312),
    ]) {
      test('$cards cards', () {
        expect(estimatedCards(cards, DeckEstimate.exact), exact);
        expect(estimatedCards(cards, DeckEstimate.half), half);
        expect(estimatedCards(cards, DeckEstimate.whole), whole);
      });
    }

    test('cards from decks', () {
      expect(cardsFromDecks(3.5), 182);
      expect(cardsFromDecks(0.5), 26);
      expect(cardsFromDecks(6), 312);
    });
  });

  test('formatting', () {
    expect([signed(3), signed(-4), signed(0)], ['+3', '\u22124', '0']);
    expect(signed(-1.5), '\u22121.5');
    expect(
      [spokenSigned(3), spokenSigned(-4), spokenSigned(0)],
      ['plus 3', 'minus 4', 'zero'],
    );
    expect(
      [formatDecks(4.5), formatDecks(4), formatDecks(0.5)],
      ['4.5', '4', '0.5'],
    );
  });

  group('running counter', () {
    test('counts cards as they are seen', () {
      final counter = RunningCounter(system: CountingSystem.hiLo, decks: 6)
        ..seeAll(PlayingCard.parseAll('2s 5d Kh 7c As 6h'));
      expect(counter.running, 1);
      expect(counter.cardsSeen, 6);
      expect(counter.cardsRemaining, 306);
    });

    test('KO starts at its initial count and resets to it', () {
      final counter = RunningCounter(system: CountingSystem.ko, decks: 6);
      expect(counter.running, -20);
      counter.see(PlayingCard.parse('7s'));
      expect(counter.running, -19);
      counter.reset();
      expect(counter.running, -20);
      expect(counter.cardsSeen, 0);
      expect(counter.undo(), isFalse);
    });

    test('undo takes back cards and manual tags one at a time', () {
      final counter = RunningCounter(system: CountingSystem.zen, decks: 1)
        ..see(PlayingCard.parse('5s'))
        ..addTag(0)
        ..addTag(-2);
      expect(counter.running, 0);
      expect(counter.undo(), isTrue);
      expect((counter.running, counter.cardsSeen), (2, 2));
      expect(counter.undo(), isTrue);
      expect((counter.running, counter.cardsSeen), (2, 1));
      expect(counter.undo(), isTrue);
      expect((counter.running, counter.cardsSeen), (0, 0));
      expect(counter.undo(), isFalse);
      expect((counter.running, counter.cardsSeen), (0, 0));
    });

    test('cards remaining never goes below zero', () {
      final counter = RunningCounter(system: CountingSystem.hiLo, decks: 1);
      for (var i = 0; i < 60; i++) {
        counter.addTag(0);
      }
      expect(counter.cardsSeen, 60);
      expect(counter.cardsRemaining, 0);
    });
  });
}

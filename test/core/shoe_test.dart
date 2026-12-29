import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:flutter_test/flutter_test.dart';

List<PlayingCard> drain(Shoe shoe) => [
  for (var left = shoe.cardsRemaining; left > 0; left--) shoe.draw(),
];

Shoe seeded(int seed, {int decks = 6, double penetration = 0.75}) =>
    Shoe(decks: decks, penetration: penetration, random: Random(seed));

void main() {
  for (final decks in [1, 2, 4, 6, 8]) {
    test('$decks deck shoe holds every card $decks times', () {
      final shoe = seeded(1, decks: decks);
      expect(shoe.totalCards, decks * 52);
      expect(shoe.cardsRemaining, decks * 52);
      final counts = <PlayingCard, int>{};
      for (final card in drain(shoe)) {
        counts.update(card, (n) => n + 1, ifAbsent: () => 1);
      }
      expect(counts, {for (final c in PlayingCard.deck()) c: decks});
    });

    test('a $decks deck shoe ends every system on its known total', () {
      final cards = drain(seeded(2, decks: decks));
      for (final system in CountingSystem.values) {
        final counter = RunningCounter(system: system, decks: decks)
          ..seeAll(cards);
        expect(
          counter.running,
          system == CountingSystem.ko ? 4 : 0,
          reason: system.label,
        );
      }
    });
  }

  test('the same seed gives the same order, also after a reshuffle', () {
    final a = seeded(42);
    final b = seeded(42);
    final first = drain(a);
    expect(first, drain(b));
    a.shuffle();
    b.shuffle();
    final second = drain(a);
    expect(second, drain(b));
    expect(second, isNot(first));
    expect(drain(seeded(43)), isNot(first));
  });

  test('shuffling is even: each rank leads about as often as any other', () {
    final random = Random(7);
    final shoe = Shoe(decks: 1, penetration: 1, random: random);
    final leads = <Rank, int>{};
    for (var i = 0; i < 13000; i++) {
      shoe.shuffle();
      leads.update(shoe.draw().rank, (n) => n + 1, ifAbsent: () => 1);
    }
    for (final rank in Rank.values) {
      expect(leads[rank], inInclusiveRange(850, 1150), reason: rank.name);
    }
  });

  test('drawing moves cards from remaining to dealt', () {
    final shoe = seeded(3, decks: 1);
    for (var i = 1; i <= 52; i++) {
      shoe.draw();
      expect(shoe.cardsDealt, i);
      expect(shoe.cardsRemaining, 52 - i);
    }
    expect(shoe.draw, throwsStateError);
  });

  group('cut card', () {
    for (final (decks, penetration, cut) in [
      (6, 0.75, 234),
      (6, 0.5, 156),
      (8, 0.85, 353), // 353.6
      (1, 0.6, 31), // 31.2
      (2, 1.0, 104),
    ]) {
      test('$decks decks at $penetration is reached at card $cut', () {
        final shoe = seeded(4, decks: decks, penetration: penetration);
        for (var i = 1; i < cut; i++) {
          shoe.draw();
        }
        expect(shoe.cutCardReached, isFalse);
        shoe.draw();
        expect(shoe.cutCardReached, isTrue);
        shoe.shuffle();
        expect(shoe.cutCardReached, isFalse);
      });
    }
  });

  test('shuffle leaves out the excluded cards, one copy each', () {
    final shoe = seeded(5, decks: 2);
    final table = PlayingCard.parseAll('As As Kd');
    shoe.shuffle(excluding: table);
    expect(shoe.totalCards, 104);
    expect(shoe.cardsDealt, 3);
    final cards = drain(shoe);
    expect(cards, hasLength(101));
    int count(String code) =>
        cards.where((c) => c == PlayingCard.parse(code)).length;
    expect(count('As'), 0);
    expect(count('Kd'), 1);
    expect(count('Qd'), 2);
  });

  group('stacked', () {
    test('deals in order, then fails', () {
      final cards = PlayingCard.parseAll('As Kd 5h');
      final shoe = Shoe.stacked(cards);
      expect(shoe.decks, 6);
      expect(shoe.totalCards, 3);
      expect(drain(shoe), cards);
      expect(shoe.draw, throwsStateError);
      expect(cards, hasLength(3), reason: 'the given list is untouched');
    });

    test('follows its own cut card', () {
      final shoe = Shoe.stacked(
        PlayingCard.parseAll('2s 3s 4s 5s'),
        penetration: 0.5,
      )..draw();
      expect(shoe.cutCardReached, isFalse);
      shoe.draw();
      expect(shoe.cutCardReached, isTrue);
    });

    test('becomes a full shoe when shuffled with a random source', () {
      final shoe = Shoe.stacked(
        PlayingCard.parseAll('2s'),
        decks: 2,
        random: Random(1),
      )..shuffle();
      expect(shoe.totalCards, 104);
      expect(shoe.cardsRemaining, 104);
    });

    test('cannot be shuffled without one', () {
      expect(
        Shoe.stacked(PlayingCard.parseAll('2s')).shuffle,
        throwsStateError,
      );
    });
  });
}

import 'package:ace_count/core/cards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('deck', () {
    test('has 52 different cards, 13 per suit and 4 per rank', () {
      final deck = PlayingCard.deck();
      expect(deck, hasLength(52));
      expect(deck.toSet(), hasLength(52));
      for (final suit in Suit.values) {
        expect(deck.where((c) => c.suit == suit), hasLength(13));
      }
      for (final rank in Rank.values) {
        expect(deck.where((c) => c.rank == rank), hasLength(4));
      }
    });

    test('has a fixed order and is a fresh list each time', () {
      final first = PlayingCard.deck();
      final expected = List.of(first);
      first.clear();
      expect(PlayingCard.deck(), expected);
    });
  });

  test('ranks have their blackjack values', () {
    expect(
      [for (final r in Rank.values) r.value],
      [2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 11],
    );
    expect(Rank.values.where((r) => r.isTen), [
      Rank.ten,
      Rank.jack,
      Rank.queen,
      Rank.king,
    ]);
    expect(Rank.values.where((r) => r.isAce), [Rank.ace]);
  });

  test('suits have colours and symbols', () {
    expect(Suit.values.where((s) => s.isRed), [Suit.diamonds, Suit.hearts]);
    expect([for (final s in Suit.values) s.symbol], ['♣', '♦', '♥', '♠']);
  });

  test('labels and spoken names', () {
    const queen = PlayingCard(Rank.queen, Suit.spades);
    expect(queen.label, 'Q♠');
    expect('$queen', 'Q♠');
    expect(queen.spoken, 'queen of spades');
    expect(queen.value, 10);
    expect(const PlayingCard(Rank.ten, Suit.hearts).label, '10♥');
    expect(const PlayingCard(Rank.seven, Suit.clubs).spoken, '7 of clubs');
    expect(
      const PlayingCard(Rank.ace, Suit.diamonds).spoken,
      'ace of diamonds',
    );
  });

  test('equality is by rank and suit', () {
    final parsed = PlayingCard.parse('8h');
    const same = PlayingCard(Rank.eight, Suit.hearts);
    expect(parsed, same);
    expect(parsed.hashCode, same.hashCode);
    expect(parsed, isNot(const PlayingCard(Rank.eight, Suit.spades)));
    expect(parsed, isNot(const PlayingCard(Rank.nine, Suit.hearts)));
  });

  group('parse', () {
    test('round trips every card', () {
      for (final card in PlayingCard.deck()) {
        final suit = card.suit.name[0];
        expect(PlayingCard.parse('${card.rank.label}$suit'), card);
        expect(
          PlayingCard.parse('${card.rank.label}$suit'.toLowerCase()),
          card,
        );
      }
    });

    test('takes T and 10 for a ten', () {
      const ten = PlayingCard(Rank.ten, Suit.diamonds);
      expect(PlayingCard.parse('Td'), ten);
      expect(PlayingCard.parse('10D'), ten);
    });

    test('rejects anything else', () {
      for (final bad in ['', ' ', 'A', '1s', '11h', 'Ax', 'Zs', 'AsKs']) {
        expect(
          () => PlayingCard.parse(bad),
          throwsFormatException,
          reason: '"$bad"',
        );
      }
    });

    test('parseAll splits on spaces', () {
      expect(PlayingCard.parseAll(''), isEmpty);
      expect(PlayingCard.parseAll('  As   Td '), const [
        PlayingCard(Rank.ace, Suit.spades),
        PlayingCard(Rank.ten, Suit.diamonds),
      ]);
      expect(() => PlayingCard.parseAll('As ?'), throwsFormatException);
    });
  });
}

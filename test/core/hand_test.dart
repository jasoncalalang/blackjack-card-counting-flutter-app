import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/hand.dart';
import 'package:flutter_test/flutter_test.dart';

BlackjackHand hand(String cards, {bool fromSplit = false}) =>
    BlackjackHand(PlayingCard.parseAll(cards), fromSplit: fromSplit);

void main() {
  // cards, total, soft, pair, description
  for (final (cards, total, soft, pair, text) in [
    ('Ts 6h', 16, false, null, 'hard 16'),
    ('As 7h', 18, true, null, 'soft 18'),
    ('As 6h Td', 17, false, null, 'hard 17'),
    ('As Ah', 12, true, 11, 'pair of aces'),
    ('As Ah 9d', 21, true, null, 'soft 21'),
    ('As Ah Ad Ac', 14, true, null, 'soft 14'),
    ('As Ah Td', 12, false, null, 'hard 12'),
    ('8s 8h', 16, false, 8, 'pair of 8s'),
    ('Ks Th', 20, false, 10, 'pair of 10s'),
    ('8s 8h 2d', 18, false, null, 'hard 18'),
    ('As Kh', 21, true, null, 'blackjack'),
    ('7s 7h 7d', 21, false, null, 'hard 21'),
    ('Ts 6h Kd', 26, false, null, 'hard 26'),
    ('5s', 5, false, null, 'hard 5'),
    ('As', 11, true, null, 'soft 11'),
  ]) {
    test(cards, () {
      final h = hand(cards);
      expect(h.total, total);
      expect(h.isSoft, soft);
      expect(h.pairValue, pair);
      expect(h.isPair, pair != null);
      expect(h.key, (total: total, soft: soft, pair: pair));
      expect(h.describe, text);
      expect(h.isBust, total > 21);
    });
  }

  test('blackjack needs two original cards', () {
    expect(hand('As Kh').isBlackjack, isTrue);
    expect(hand('7s 7h 7d').isBlackjack, isFalse);
    final split = hand('As Kh', fromSplit: true);
    expect(split.isBlackjack, isFalse);
    expect(split.total, 21);
    expect(split.describe, 'soft 21');
  });

  test('add returns a new hand and keeps the split mark', () {
    final before = hand('8s', fromSplit: true);
    final after = before.add(PlayingCard.parse('3h'));
    expect(before.cards, hasLength(1));
    expect(after.total, 11);
    expect(after.fromSplit, isTrue);
  });
}

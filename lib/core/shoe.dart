import 'dart:math';

import 'package:ace_count/core/cards.dart';

/// Cards are drawn without replacement until the shoe is shuffled again.
class Shoe {
  /// A full shoe, shuffled (Fisher-Yates) with the given random source.
  Shoe({
    required this.decks,
    required this.penetration,
    required Random this._random,
  }) : totalCards = decks * 52 {
    shuffle();
  }

  /// Deals [cards] first to last, then StateError. For tests and lessons.
  Shoe.stacked(
    List<PlayingCard> cards, {
    this.decks = 6,
    this.penetration = 1.0,
    this._random,
  }) : totalCards = cards.length,
       _cards = cards.reversed.toList();

  final Random? _random;
  List<PlayingCard> _cards = []; // drawn from the end
  final int decks;
  final double penetration;
  int totalCards;
  int get cardsRemaining => _cards.length;
  int get cardsDealt => totalCards - _cards.length;

  /// True once the dealt share of the shoe reaches [penetration].
  bool get cutCardReached => cardsDealt >= (totalCards * penetration).floor();

  PlayingCard draw() {
    if (_cards.isEmpty) throw StateError('The shoe is empty');
    return _cards.removeLast();
  }

  /// Full rebuild minus [excluding] (cards still on the table), then shuffled.
  /// The excluded cards count as dealt.
  void shuffle({Iterable<PlayingCard> excluding = const []}) {
    final random = _random;
    if (random == null) {
      throw StateError('A stacked shoe without a Random cannot be shuffled');
    }
    final cards = [for (var i = 0; i < decks; i++) ...PlayingCard.deck()];
    excluding.forEach(cards.remove);
    for (var i = cards.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final t = cards[i];
      cards[i] = cards[j];
      cards[j] = t;
    }
    totalCards = decks * 52;
    _cards = cards;
  }
}

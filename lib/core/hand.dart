import 'package:ace_count/core/cards.dart';

/// What a hand looks like to the strategy tables. pair = card value or null.
typedef HandKey = ({int total, bool soft, int? pair});

class BlackjackHand {
  const BlackjackHand(this.cards, {this.fromSplit = false});
  final List<PlayingCard> cards;
  final bool fromSplit;
  int get total => isSoft ? _hardTotal + 10 : _hardTotal;

  /// Every ace as 1.
  int get _hardTotal => cards.fold(
    0,
    (sum, c) => sum + (c.rank.isAce ? 1 : c.value),
  ); // best total <= 21, else the hard total
  bool get isSoft =>
      cards.any((c) => c.rank.isAce) && _hardTotal <= 11; // an ace counts as 11
  bool get isBust => total > 21;
  bool get isPair =>
      cards.length == 2 &&
      cards[0].value ==
          cards[1].value; // two cards of equal VALUE (K,T is a pair)
  bool get isBlackjack =>
      cards.length == 2 &&
      total == 21 &&
      !fromSplit; // two cards, 21, not fromSplit
  int? get pairValue => isPair ? cards[0].value : null;
  HandKey get key => (total: total, soft: isSoft, pair: pairValue);
  String get describe {
    if (isBlackjack) return 'blackjack';
    final pair = pairValue;
    if (pair != null) return pair == 11 ? 'pair of aces' : 'pair of ${pair}s';
    return '${isSoft ? 'soft' : 'hard'} $total';
  } // 'soft 18', 'pair of 8s', 'hard 16', 'blackjack'

  BlackjackHand add(PlayingCard card) =>
      BlackjackHand([...cards, card], fromSplit: fromSplit);
}

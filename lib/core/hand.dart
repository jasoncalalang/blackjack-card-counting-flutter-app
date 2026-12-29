import 'package:ace_count/core/cards.dart';

/// What a hand looks like to the strategy tables. pair = card value or null.
typedef HandKey = ({int total, bool soft, int? pair});

/// An immutable hand of the player or the dealer.
class BlackjackHand {
  const BlackjackHand(this.cards, {this.fromSplit = false});
  final List<PlayingCard> cards;
  final bool fromSplit;

  /// The best total of 21 or less, else the hard total.
  int get total => isSoft ? _hardTotal + 10 : _hardTotal;

  /// Every ace as 1.
  int get _hardTotal =>
      cards.fold(0, (sum, c) => sum + (c.rank.isAce ? 1 : c.value));

  /// An ace counts as 11.
  bool get isSoft => cards.any((c) => c.rank.isAce) && _hardTotal <= 11;
  bool get isBust => total > 21;

  /// Two cards of equal value, so K,T is a pair.
  bool get isPair => cards.length == 2 && cards[0].value == cards[1].value;

  /// 21 with the first two cards. Never after a split.
  bool get isBlackjack => cards.length == 2 && total == 21 && !fromSplit;
  int? get pairValue => isPair ? cards[0].value : null;
  HandKey get key => (total: total, soft: isSoft, pair: pairValue);

  /// 'soft 18', 'pair of 8s', 'hard 16' or 'blackjack'.
  String get describe {
    if (isBlackjack) return 'blackjack';
    final pair = pairValue;
    if (pair != null) return pair == 11 ? 'pair of aces' : 'pair of ${pair}s';
    return '${isSoft ? 'soft' : 'hard'} $total';
  }

  BlackjackHand add(PlayingCard card) =>
      BlackjackHand([...cards, card], fromSplit: fromSplit);
}

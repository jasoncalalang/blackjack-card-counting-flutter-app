import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/strategy/charts.dart';

/// Short text for an event, so a whole round can be compared as a list.
String describe(RoundEvent event) => switch (event) {
  ShoeShuffled(:final inPlay) => 'shuffle[${inPlay.map(code).join(' ')}]',
  CardDealt(toDealer: true, :final faceUp, :final card) =>
    faceUp ? 'dealer ${code(card)}' : 'hole',
  CardDealt(:final card, :final handIndex) => 'player$handIndex ${code(card)}',
  InsuranceOffered() => 'insurance?',
  InsuranceResolved(:final taken, :final won, :final net) =>
    'insurance ${taken ? (won ? 'won' : 'lost') : 'declined'} $net',
  DealerPeeked(:final blackjack) => 'peek $blackjack',
  HandActivated(:final handIndex) => 'hand$handIndex',
  ActionTaken(:final handIndex, :final action) => '${action.name}$handIndex',
  HoleCardRevealed(:final card) => 'reveal ${code(card)}',
  HandSettled(:final handIndex, :final outcome, :final net) =>
    'settle$handIndex ${outcome.name} $net',
  RoundEnded(:final net) => 'end $net',
};

String code(PlayingCard card) =>
    '${card.rank.label == '10' ? 'T' : card.rank.label}${card.suit.name[0]}';

/// Counts the way the table does: from the events alone.
void follow(RunningCounter counter, Iterable<RoundEvent> events) {
  for (final event in events) {
    switch (event) {
      case ShoeShuffled(:final inPlay):
        counter
          ..reset()
          ..seeAll(inPlay);
      case CardDealt(faceUp: true, :final card):
      case HoleCardRevealed(:final card):
        counter.see(card);
      default:
    }
  }
}

/// Multi-deck basic strategy for S17 with double after split and no surrender.
/// Written out here so the simulation does not depend on the app's own charts.
PlayerAction basicPlay(BlackjackHand hand, int up, Set<PlayerAction> legal) {
  final total = hand.total;
  final canDouble = legal.contains(PlayerAction.doubleDown);
  PlayerAction doubleOr(PlayerAction other) =>
      canDouble ? PlayerAction.doubleDown : other;

  if (legal.contains(PlayerAction.split)) {
    final split = switch (hand.pairValue) {
      11 || 8 => true,
      9 => up <= 9 && up != 7,
      7 || 3 || 2 => up <= 7,
      6 => up <= 6,
      4 => up == 5 || up == 6,
      _ => false,
    };
    if (split) return PlayerAction.split;
  }
  if (hand.isSoft) {
    final low = switch (total) {
      13 || 14 => 5,
      15 || 16 => 4,
      17 || 18 => 3,
      _ => 99,
    };
    final wantsDouble = up >= low && up <= 6;
    if (total >= 19) return PlayerAction.stand;
    if (total == 18) {
      if (wantsDouble) return doubleOr(PlayerAction.stand);
      return up <= 8 ? PlayerAction.stand : PlayerAction.hit;
    }
    return wantsDouble ? doubleOr(PlayerAction.hit) : PlayerAction.hit;
  }
  if (total >= 17) return PlayerAction.stand;
  if (total >= 13) return up <= 6 ? PlayerAction.stand : PlayerAction.hit;
  if (total == 12) {
    return up >= 4 && up <= 6 ? PlayerAction.stand : PlayerAction.hit;
  }
  final wantsDouble = switch (total) {
    11 || 10 => up < (total == 11 ? 11 : 10),
    9 => up >= 3 && up <= 6,
    _ => false,
  };
  return wantsDouble ? doubleOr(PlayerAction.hit) : PlayerAction.hit;
}

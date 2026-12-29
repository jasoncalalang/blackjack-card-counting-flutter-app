import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';

/// '1 card', '3 cards'.
String plural(num n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

/// '16', 'soft 17', 'blackjack' or '24, bust'.
String handTotal(BlackjackHand hand) {
  if (hand.isBlackjack) return 'blackjack';
  if (hand.isBust) return '${hand.total}, bust';
  return hand.isSoft ? 'soft ${hand.total}' : '${hand.total}';
}

/// Like [handTotal], with 'hard' said aloud.
String spokenTotal(BlackjackHand hand) =>
    hand.isBlackjack || hand.isBust || hand.isSoft
    ? handTotal(hand)
    : 'hard ${hand.total}';

String outcomeWord(HandOutcome outcome, Cents net) => switch (outcome) {
  HandOutcome.win || HandOutcome.blackjack => 'won ${formatChips(net)}',
  HandOutcome.push => 'push',
  _ => 'lost ${formatChips(net.abs())}',
};

/// 'You win 15', 'You lose 15', 'Push' or 'You break even'.
String resultTitle(Cents net, {required bool singlePush}) {
  if (net > 0) return 'You win ${formatChips(net)}';
  if (net < 0) return 'You lose ${formatChips(-net)}';
  return singlePush ? 'Push' : 'You break even';
}

/// Why one hand ended as it did.
String outcomeReason(
  HandOutcome outcome,
  BlackjackHand hand,
  BlackjackHand dealer,
  GameRules rules,
) => switch (outcome) {
  HandOutcome.blackjack => 'Blackjack pays ${rules.payout.label}.',
  HandOutcome.bust => 'You went over 21 with ${hand.total}.',
  HandOutcome.surrender => 'You gave up half the bet.',
  HandOutcome.push when hand.isBlackjack => 'You both have blackjack.',
  HandOutcome.push => 'You both have ${hand.total}.',
  HandOutcome.win when dealer.isBust =>
    'The dealer busts with ${dealer.total}.',
  HandOutcome.win => '${hand.total} beats ${dealer.total}.',
  HandOutcome.lose when dealer.isBlackjack => 'The dealer has blackjack.',
  HandOutcome.lose => '${dealer.total} beats your ${hand.total}.',
};

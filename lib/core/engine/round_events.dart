import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';

enum RoundPhase { betting, insurance, playerTurn, settled }

enum HandStatus { active, stood, busted, doubled, surrendered, blackjack }

enum HandOutcome { win, lose, push, blackjack, surrender, bust }

class PlayerHandState {
  const PlayerHandState({
    required this.hand,
    required this.bet,
    required this.status,
    this.outcome,
    this.net,
  });
  final BlackjackHand hand;
  final Cents bet; // doubled after a double
  final HandStatus status;
  final HandOutcome? outcome;
  final Cents? net; // profit (+) or loss (-)
}

sealed class RoundEvent {
  const RoundEvent();
}

/// Reset the counter, then count [inPlay] (face-up cards still on the table).
class ShoeShuffled extends RoundEvent {
  const ShoeShuffled({this.inPlay = const []});
  final List<PlayingCard> inPlay;
}

class CardDealt extends RoundEvent {
  const CardDealt(
    this.card, {
    required this.toDealer,
    this.faceUp = true,
    this.handIndex = 0,
  });
  final PlayingCard card;
  final bool toDealer, faceUp;
  final int handIndex;
}

class InsuranceOffered extends RoundEvent {
  const InsuranceOffered();
}

class InsuranceResolved extends RoundEvent {
  const InsuranceResolved({
    required this.taken,
    required this.won,
    required this.net,
  });
  final bool taken, won;
  final Cents net;
}

class DealerPeeked extends RoundEvent {
  const DealerPeeked({required this.blackjack});
  final bool blackjack;
}

class HandActivated extends RoundEvent {
  const HandActivated(this.handIndex);
  final int handIndex;
}

class ActionTaken extends RoundEvent {
  const ActionTaken(this.handIndex, this.action);
  final int handIndex;
  final PlayerAction action;
}

class HoleCardRevealed extends RoundEvent {
  const HoleCardRevealed(this.card);
  final PlayingCard card;
}

class HandSettled extends RoundEvent {
  const HandSettled(this.handIndex, this.outcome, this.net);
  final int handIndex;
  final HandOutcome outcome;
  final Cents net;
}

class RoundEnded extends RoundEvent {
  const RoundEnded(this.net);
  final Cents net; // includes insurance
}

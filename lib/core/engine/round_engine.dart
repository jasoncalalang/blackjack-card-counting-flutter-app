import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/core/strategy/charts.dart';

/// One player against the dealer, one round at a time.
///
/// Every call runs to the next point where the player must decide and returns
/// what happened, in order. A call in the wrong phase, an illegal action or a
/// bet that is not allowed throws [StateError] or [ArgumentError] before
/// anything changes.
///
/// To keep a count, follow the events: count every face-up [CardDealt] and
/// every [HoleCardRevealed], and start again on [ShoeShuffled].
class RoundEngine {
  RoundEngine({
    required this.rules,
    required this.shoe,
    required this._bankroll,
  });

  final GameRules rules;
  final Shoe shoe;

  Cents _bankroll;
  RoundPhase _phase = RoundPhase.betting;
  List<PlayerHandState> _hands = [];
  int _active = 0;
  List<PlayingCard> _dealer = [];
  bool _holeRevealed = false;
  Cents _insuranceNet = 0;

  RoundPhase get phase => _phase;

  /// Stakes leave it when placed and come back, with any winnings, when the
  /// round is settled.
  Cents get bankroll => _bankroll;

  /// Fresh chips. Only between hands, when no stake is out.
  void replaceBankroll(Cents bankroll) {
    if (_phase != RoundPhase.betting && _phase != RoundPhase.settled) {
      throw StateError('A bet is on the table');
    }
    _bankroll = bankroll;
  }

  /// In table order. A split puts the new hand straight after the one it came
  /// from, so the hands behind it move up by one index.
  List<PlayerHandState> get hands => List.unmodifiable(_hands);

  /// The hand to act; after the player's turn, the last one that acted.
  int get activeHand => _active;

  /// Up card first, then the hole card, also while [holeHidden] is true.
  List<PlayingCard> get dealerCards => List.unmodifiable(_dealer);
  bool get holeHidden => _dealer.length == 2 && !_holeRevealed;
  PlayingCard? get dealerUp => _dealer.isEmpty ? null : _dealer.first;

  /// Empty outside the player's turn.
  Set<PlayerAction> get legalActions {
    if (_phase != RoundPhase.playerTurn) return const {};
    final state = _hands[_active];
    final hand = state.hand;
    final firstTwo = hand.cards.length == 2;
    final canMatchBet = _bankroll >= state.bet;
    return {
      PlayerAction.hit,
      PlayerAction.stand,
      if (firstTwo &&
          canMatchBet &&
          (!hand.fromSplit || rules.doubleAfterSplit))
        PlayerAction.doubleDown,
      if (hand.isPair && canMatchBet && _hands.length < GameRules.maxHands)
        PlayerAction.split,
      if (firstTwo && !hand.fromSplit && rules.lateSurrender)
        PlayerAction.surrender,
    };
  }

  /// True in the insurance phase when the bankroll covers half the bet.
  bool get canInsure =>
      _phase == RoundPhase.insurance && _bankroll >= _insuranceStake;

  /// Bets are whole chips, so half a bet is exact.
  Cents get _insuranceStake => _hands.first.bet ~/ 2;

  /// settled -> betting. Clears the table and shuffles if the cut card came
  /// out; otherwise returns an empty list.
  List<RoundEvent> prepareNextRound() {
    _require(RoundPhase.settled);
    final shuffle = shoe.cutCardReached;
    if (shuffle) shoe.shuffle();
    _hands = [];
    _dealer = [];
    _active = 0;
    _holeRevealed = false;
    _insuranceNet = 0;
    _phase = RoundPhase.betting;
    return [if (shuffle) const ShoeShuffled()];
  }

  /// Takes the stake and deals. Betting phase only; [bet] is in whole chips.
  List<RoundEvent> placeBet(Cents bet) {
    _require(RoundPhase.betting);
    if (bet < chip || bet % chip != 0) {
      throw ArgumentError.value(bet, 'bet', 'Must be one or more whole chips');
    }
    if (bet > _bankroll) {
      throw ArgumentError.value(bet, 'bet', 'More than the bankroll');
    }
    final events = <RoundEvent>[];
    _bankroll -= bet;
    _hands = [
      PlayerHandState(
        hand: const BlackjackHand([]),
        bet: bet,
        status: HandStatus.active,
      ),
    ];
    _dealToPlayer(0, events);
    _dealToDealer(events);
    _dealToPlayer(0, events);
    _dealToDealer(events, faceUp: false);
    if (_hands.first.hand.isBlackjack) _setStatus(0, HandStatus.blackjack);

    final up = _dealer.first;
    if (up.rank.isAce) {
      _phase = RoundPhase.insurance;
      events.add(const InsuranceOffered());
      return events;
    }
    if (up.rank.isTen) {
      events.add(DealerPeeked(blackjack: _dealerHand.isBlackjack));
    }
    _startPlay(events);
    return events;
  }

  /// Insurance costs half the bet and pays 2:1. It is settled as soon as the
  /// dealer has peeked, separately from the hand.
  List<RoundEvent> resolveInsurance({required bool take}) {
    _require(RoundPhase.insurance);
    if (take && !canInsure) {
      throw StateError('The bankroll does not cover insurance');
    }
    final dealerBlackjack = _dealerHand.isBlackjack;
    final events = <RoundEvent>[DealerPeeked(blackjack: dealerBlackjack)];
    if (take) {
      _insuranceNet = dealerBlackjack ? _insuranceStake * 2 : -_insuranceStake;
      _bankroll += _insuranceNet;
    }
    if (dealerBlackjack) _revealHole(events);
    events.add(
      InsuranceResolved(
        taken: take,
        won: take && dealerBlackjack,
        net: _insuranceNet,
      ),
    );
    _startPlay(events);
    return events;
  }

  /// Plays [action] on the active hand. When it was the last hand, the dealer
  /// plays and the round is settled in the same call.
  List<RoundEvent> act(PlayerAction action) {
    _require(RoundPhase.playerTurn);
    if (!legalActions.contains(action)) {
      throw StateError('${action.label} is not allowed now');
    }
    final i = _active;
    final events = <RoundEvent>[ActionTaken(i, action)];
    switch (action) {
      case PlayerAction.hit:
        _dealToPlayer(i, events);
        _endHandIfComplete(i);
      case PlayerAction.stand:
        _setStatus(i, HandStatus.stood);
      case PlayerAction.doubleDown:
        final before = _hands[i];
        _bankroll -= before.bet;
        _hands[i] = PlayerHandState(
          hand: before.hand,
          bet: before.bet * 2,
          status: before.status,
        );
        _dealToPlayer(i, events);
        _setStatus(
          i,
          _hands[i].hand.isBust ? HandStatus.busted : HandStatus.doubled,
        );
      case PlayerAction.split:
        final before = _hands[i];
        _bankroll -= before.bet;
        _hands.replaceRange(i, i + 1, [
          for (final card in before.hand.cards)
            PlayerHandState(
              hand: BlackjackHand([card], fromSplit: true),
              bet: before.bet,
              status: HandStatus.active,
            ),
        ]);
        _dealToPlayer(i, events);
        _endHandIfComplete(i);
      case PlayerAction.surrender:
        _setStatus(i, HandStatus.surrendered);
    }
    _advance(events);
    return events;
  }

  void _require(RoundPhase expected) {
    if (_phase != expected) {
      throw StateError(
        'Needs phase ${expected.name}, but it is ${_phase.name}',
      );
    }
  }

  BlackjackHand get _dealerHand => BlackjackHand(_dealer);

  /// After the peek: either a blackjack ends the round, or the player acts.
  void _startPlay(List<RoundEvent> events) {
    if (_dealerHand.isBlackjack ||
        _hands.first.status == HandStatus.blackjack) {
      _settle(events);
      return;
    }
    _phase = RoundPhase.playerTurn;
    events.add(const HandActivated(0));
  }

  /// Moves to the next hand that needs a decision, or finishes the round.
  void _advance(List<RoundEvent> events) {
    while (_hands[_active].status != HandStatus.active) {
      if (_active == _hands.length - 1) {
        _playDealer(events);
        _settle(events);
        return;
      }
      _active++;
      events.add(HandActivated(_active));
      // Only a split leaves hands waiting, each with a single card.
      _dealToPlayer(_active, events);
      _endHandIfComplete(_active);
    }
  }

  /// Bust and 21 end a hand, and split aces get one card each.
  void _endHandIfComplete(int i) {
    final hand = _hands[i].hand;
    if (hand.isBust) {
      _setStatus(i, HandStatus.busted);
    } else if (hand.total == 21 ||
        (hand.fromSplit && hand.cards.first.rank.isAce)) {
      _setStatus(i, HandStatus.stood);
    }
  }

  /// The hole card is always turned over, but the dealer draws only when a
  /// hand is still waiting for a result.
  void _playDealer(List<RoundEvent> events) {
    _revealHole(events);
    final contested = _hands.any(
      (h) => h.status == HandStatus.stood || h.status == HandStatus.doubled,
    );
    if (!contested) return;
    while (_dealerMustHit) {
      _dealToDealer(events);
    }
  }

  bool get _dealerMustHit {
    final hand = _dealerHand;
    return hand.total < 17 ||
        (hand.total == 17 && hand.isSoft && rules.hitSoft17);
  }

  void _settle(List<RoundEvent> events) {
    _revealHole(events);
    final dealer = _dealerHand;
    var roundNet = _insuranceNet;
    for (var i = 0; i < _hands.length; i++) {
      final state = _hands[i];
      final outcome = _outcome(state, dealer);
      final net = switch (outcome) {
        HandOutcome.win => state.bet,
        HandOutcome.blackjack => rules.payout.winnings(state.bet),
        HandOutcome.push => 0,
        HandOutcome.surrender => -(state.bet ~/ 2),
        HandOutcome.lose || HandOutcome.bust => -state.bet,
      };
      _bankroll += state.bet + net;
      roundNet += net;
      _hands[i] = PlayerHandState(
        hand: state.hand,
        bet: state.bet,
        status: state.status,
        outcome: outcome,
        net: net,
      );
      events.add(HandSettled(i, outcome, net));
    }
    _phase = RoundPhase.settled;
    events.add(RoundEnded(roundNet));
  }

  static HandOutcome _outcome(PlayerHandState state, BlackjackHand dealer) {
    if (state.status == HandStatus.busted) return HandOutcome.bust;
    if (state.status == HandStatus.surrendered) return HandOutcome.surrender;
    if (state.status == HandStatus.blackjack) {
      return dealer.isBlackjack ? HandOutcome.push : HandOutcome.blackjack;
    }
    if (dealer.isBlackjack) return HandOutcome.lose;
    final total = state.hand.total;
    if (dealer.isBust || total > dealer.total) return HandOutcome.win;
    return total == dealer.total ? HandOutcome.push : HandOutcome.lose;
  }

  void _setStatus(int i, HandStatus status) {
    final state = _hands[i];
    _hands[i] = PlayerHandState(
      hand: state.hand,
      bet: state.bet,
      status: status,
    );
  }

  void _dealToPlayer(int i, List<RoundEvent> events) {
    final card = _draw(events);
    final state = _hands[i];
    _hands[i] = PlayerHandState(
      hand: state.hand.add(card),
      bet: state.bet,
      status: state.status,
    );
    events.add(CardDealt(card, toDealer: false, handIndex: i));
  }

  void _dealToDealer(List<RoundEvent> events, {bool faceUp = true}) {
    final card = _draw(events);
    _dealer.add(card);
    events.add(CardDealt(card, toDealer: true, faceUp: faceUp));
  }

  void _revealHole(List<RoundEvent> events) {
    if (_holeRevealed) return;
    _holeRevealed = true;
    events.add(HoleCardRevealed(_dealer[1]));
  }

  /// The cut card never interrupts a round. Only a completely empty shoe does:
  /// then everything that is not on the table is shuffled and dealt again.
  PlayingCard _draw(List<RoundEvent> events) {
    if (shoe.cardsRemaining == 0) {
      final playerCards = [for (final h in _hands) ...h.hand.cards];
      shoe.shuffle(excluding: [...playerCards, ..._dealer]);
      events.add(
        ShoeShuffled(
          inPlay: List.unmodifiable([
            ...playerCards,
            ...holeHidden ? _dealer.take(1) : _dealer,
          ]),
        ),
      );
    }
    return shoe.draw();
  }
}

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/core/strategy/charts.dart';

class RoundEngine {
  // STUB(game-engine): holds the table state only; no round logic yet.
  RoundEngine({
    required this.rules,
    required this.shoe,
    required this.bankroll,
  });
  final GameRules rules;
  final Shoe shoe;
  RoundPhase get phase => RoundPhase.betting; // starts at betting
  final Cents bankroll; // stakes leave it when placed
  List<PlayerHandState> get hands => const [];
  int get activeHand => 0;
  List<PlayingCard> get dealerCards => const [];
  bool get holeHidden => false;
  PlayingCard? get dealerUp => null;
  Set<PlayerAction> get legalActions => const {}; // empty outside playerTurn
  bool get canInsure =>
      false; // insurance phase and bankroll covers half the bet

  /// settled -> betting. Shuffles if the cut card came out; otherwise [].
  List<RoundEvent> prepareNextRound() => throw UnimplementedError();
  List<RoundEvent> placeBet(Cents bet) =>
      throw UnimplementedError(); // betting only
  List<RoundEvent> resolveInsurance({required bool take}) =>
      throw UnimplementedError();
  List<RoundEvent> act(PlayerAction action) => throw UnimplementedError();
}

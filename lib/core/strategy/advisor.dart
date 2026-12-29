import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';

class PlayAdvice {
  const PlayAdvice({
    required this.action,
    required this.basic,
    this.deviation,
    this.alsoFine = const {},
    required this.reason,
  });
  final PlayerAction action, basic;
  final Deviation? deviation; // set only when action != basic
  final Set<PlayerAction> alsoFine;
  final String reason; // one plain sentence by hand family, or naming the index
}

enum PlayGrade { correct, mistake, missedDeviation }

class StrategyAdvisor {
  const StrategyAdvisor(this.rules);
  final GameRules rules;

  /// [trueCount] is a Hi-Lo true count; null means basic strategy only.
  PlayAdvice advise({
    required BlackjackHand hand,
    required Rank dealerUp,
    required Set<PlayerAction> legal,
    int? trueCount,
  }) => throw UnimplementedError();

  /// With deviations off, a correct deviation still counts as correct.
  PlayGrade grade(
    PlayAdvice advice,
    PlayerAction chosen, {
    required bool deviations,
  }) => throw UnimplementedError();

  /// Hi-Lo: TC >= 3. KO: running >= 3. Other systems or no count: false.
  bool takeInsurance({
    required CountingSystem system,
    int? trueCount,
    int? running,
  }) => throw UnimplementedError();
}

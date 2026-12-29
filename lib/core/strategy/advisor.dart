import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/core/strategy/reasons.dart';

class PlayAdvice {
  const PlayAdvice({
    required this.action,
    required this.basic,
    this.deviation,
    this.index,
    this.alsoFine = const {},
    required this.reason,
  });
  final PlayerAction action, basic;
  final Deviation? deviation; // set only when action != basic
  final Deviation? index; // the count decides this hand, either way
  final Set<PlayerAction> alsoFine;
  final String reason; // one plain sentence by hand family, or naming the index
}

enum PlayGrade { correct, mistake, missedDeviation }

class StrategyAdvisor {
  const StrategyAdvisor(this.rules);
  final GameRules rules;

  /// [trueCount] is a Hi-Lo true count rounded down, as the indices are; null
  /// means basic strategy only.
  ///
  /// Order: surrender index, basic surrender, split, Illustrious 18, basic.
  /// A pair that basic strategy splits never uses a hard-total deviation.
  PlayAdvice advise({
    required BlackjackHand hand,
    required Rank dealerUp,
    required Set<PlayerAction> legal,
    int? trueCount,
  }) {
    final key = hand.key, up = dealerUp.value;
    final basic = basicAction(key, up, legal, rules);
    final (action, used) = trueCount == null
        ? (basic, null)
        : _counted(key, up, legal, trueCount, basic);
    final deviation = action == basic ? null : used;
    final closeCall =
        trueCount == 0 &&
        action == PlayerAction.stand &&
        !key.soft &&
        key.total == 16 &&
        up == 10;
    return PlayAdvice(
      action: action,
      basic: basic,
      deviation: deviation,
      index: used,
      alsoFine: closeCall ? const {PlayerAction.hit} : const {},
      reason: used == null
          ? basicReason(key, up, action, legal)
          : deviationReason(used, action, h17: rules.hitSoft17),
    );
  }

  /// The play for this count, and the index play that decided it, if any.
  (PlayerAction, Deviation?) _counted(
    HandKey key,
    int up,
    Set<PlayerAction> legal,
    int trueCount,
    PlayerAction basic,
  ) {
    if (key.soft || basic == PlayerAction.split) return (basic, null);
    final h17 = rules.hitSoft17;
    Deviation? find(List<Deviation> plays) {
      for (final d in plays) {
        if (d.total == key.total &&
            d.up == up &&
            (d.pair == null || d.pair == key.pair)) {
          return d;
        }
      }
      return null;
    }

    var allowed = legal;
    var action = basic;
    Deviation? used;
    if (legal.contains(PlayerAction.surrender)) {
      final play = find(fab4);
      if (play != null) {
        if (trueCount >= play.index(h17: h17)) {
          return (PlayerAction.surrender, play);
        }
        // The count says keep the hand, so choose again without surrender.
        allowed = {...legal}..remove(PlayerAction.surrender);
        action = basicAction(key, up, allowed, rules);
        used = play;
      } else if (basic == PlayerAction.surrender) {
        return (basic, null);
      }
    }
    final play = find(illustrious18Plays);
    if (play != null) {
      final want = trueCount >= play.index(h17: h17)
          ? play.atOrAbove
          : play.below;
      if (allowed.contains(want) && want != action) return (want, play);
      // Below its index, or where both plays agree with basic strategy.
      if (want == action && allowed.contains(play.atOrAbove)) {
        return (action, used ?? play);
      }
    }
    return (action, used);
  }

  /// With deviations off, a correct deviation still counts as correct.
  PlayGrade grade(
    PlayAdvice advice,
    PlayerAction chosen, {
    required bool deviations,
  }) {
    if (chosen == advice.action || advice.alsoFine.contains(chosen)) {
      return PlayGrade.correct;
    }
    if (chosen != advice.basic) return PlayGrade.mistake;
    return deviations ? PlayGrade.missedDeviation : PlayGrade.correct;
  }

  /// Compares the count with [insuranceIndexFor]: the true count, rounded
  /// down, or the running count for KO. No count: false.
  bool takeInsurance({
    required CountingSystem system,
    int? trueCount,
    int? running,
  }) {
    final count = system.usesTrueCount ? trueCount : running;
    return count != null && count >= insuranceIndexFor(system);
  }
}

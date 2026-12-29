import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';

enum DiagnosisKind {
  signFlipped,
  aceCountedLow,
  aceSkipped,
  restartedAtZero,
  offByOne,
  replay,
  dividedByPlayed,
  notDivided,
  wrongRounding,
  roundedUp,
  other,
}

/// The likely reason for a wrong count.
class Diagnosis {
  const Diagnosis(this.kind, this.message);
  final DiagnosisKind kind;

  /// One or two sentences for the learner.
  final String message;
}

/// Explains a wrong running count. The first rule that fits wins, most specific
/// first. Call only when [given] differs from [correct].
///
/// [cards] are the cards counted since [start].
Diagnosis diagnoseCount({
  required int given,
  required int correct,
  required List<PlayingCard> cards,
  int start = 0,
  CountingSystem system = CountingSystem.hiLo,
}) {
  if (correct != 0 && given == -correct) {
    return const Diagnosis(
      DiagnosisKind.signFlipped,
      'Right size, wrong side of zero. Low cards add, high cards subtract.',
    );
  }
  final aces = system.tag(Rank.ace) == -1
      ? cards.where((c) => c.rank.isAce).length
      : 0;
  if (aces > 0 && given == correct + 2 * aces) {
    return Diagnosis(
      DiagnosisKind.aceCountedLow,
      'Looks like the ${aces == 1 ? 'ace was' : 'aces were'} counted as low. '
      'Aces are ${signed(-1)}.',
    );
  }
  if (aces > 0 && given == correct + aces) {
    return Diagnosis(
      DiagnosisKind.aceSkipped,
      'Did you skip ${aces == 1 ? 'an ace' : 'the aces'}? '
      'Aces are ${signed(-1)}.',
    );
  }
  if (start != 0 && given == correct - start) {
    return Diagnosis(
      DiagnosisKind.restartedAtZero,
      'You restarted at zero. '
      'This count started at ${signed(start)}: carry it on until the shuffle.',
    );
  }
  if ((given - correct).abs() == 1) {
    return const Diagnosis(
      DiagnosisKind.offByOne,
      'One off. A single card slipped.',
    );
  }
  return const Diagnosis(DiagnosisKind.replay, "Let's replay it slowly.");
}

/// Explains a wrong true count. The first rule that fits wins. Call only when
/// [given] is wrong.
///
/// [totalDecks] is the size of the shoe; without it, dividing by the decks
/// already played cannot be recognised.
Diagnosis diagnoseTrueCount({
  required int given,
  required int running,
  required double decksLeft,
  double? totalDecks,
  TrueCountRounding rounding = TrueCountRounding.floor,
}) {
  int divide(
    int count,
    int cards, [
    TrueCountRounding by = TrueCountRounding.floor,
  ]) => trueCount(running: count, cardsRemaining: cards, rounding: by);

  final floors = rounding == TrueCountRounding.floor;
  final left = cardsFromDecks(decksLeft);
  final correct = divide(running, left, rounding);

  if (totalDecks != null) {
    final played = cardsFromDecks(totalDecks) - left;
    if (played > 0 &&
        played != left &&
        given == divide(running, played, rounding)) {
      return const Diagnosis(
        DiagnosisKind.dividedByPlayed,
        'You divided by the decks already played. Use the decks left.',
      );
    }
  }
  if (given == running) {
    return const Diagnosis(
      DiagnosisKind.notDivided,
      'That is the running count. Now divide by the decks left.',
    );
  }
  final otherRounding = divide(
    running,
    left,
    floors ? TrueCountRounding.truncate : TrueCountRounding.floor,
  );
  if (otherRounding != correct && given == otherRounding) {
    return Diagnosis(
      DiagnosisKind.wrongRounding,
      floors
          ? 'Close. Below zero, round down: '
                '${signed(-1.33)} becomes ${signed(-2)}.'
          : 'Close. Your setting drops the fraction: '
                '${signed(-1.33)} becomes ${signed(-1)}.',
    );
  }
  if (given == -divide(-running, left)) {
    return const Diagnosis(DiagnosisKind.roundedUp, 'Round down, not up.');
  }
  if (correct != 0 && given == -correct) {
    return const Diagnosis(
      DiagnosisKind.signFlipped,
      'Right size, wrong side of zero. '
      'The true count keeps the sign of the running count.',
    );
  }
  return Diagnosis(
    DiagnosisKind.other,
    floors
        ? 'Divide the running count by the decks left, then round down.'
        : 'Divide the running count by the decks left, then drop the fraction.',
  );
}

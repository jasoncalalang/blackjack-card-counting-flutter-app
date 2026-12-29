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

class Diagnosis {
  const Diagnosis(this.kind, this.message);
  final DiagnosisKind kind;
  final String message; // one or two sentences, copy from LEARN section 4
}

/// Rules and order from LEARN section 4. Call only when given is wrong.
Diagnosis diagnoseCount({
  required int given,
  required int correct,
  required List<PlayingCard> cards,
  int start = 0,
  CountingSystem system = CountingSystem.hiLo,
}) => throw UnimplementedError();
Diagnosis diagnoseTrueCount({
  required int given,
  required int running,
  required double decksLeft,
  double? totalDecks,
  TrueCountRounding rounding = TrueCountRounding.floor,
}) => throw UnimplementedError();

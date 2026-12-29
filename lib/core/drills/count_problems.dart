import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';

class FlashProblem {
  const FlashProblem(this.cards, this.answer);
  final List<PlayingCard> cards; // one or two
  final int answer;
}

class RunningCountProblem {
  const RunningCountProblem({
    required this.groups,
    required this.start,
    required this.answer,
  });
  final List<List<PlayingCard>> groups;
  final int start, answer;
}

class CountdownProblem {
  const CountdownProblem({
    required this.shown,
    required this.hidden,
    required this.start,
    required this.answer,
  });
  final List<PlayingCard> shown; // 51 cards
  final PlayingCard hidden;
  final int start, answer; // answer is the count after `shown`
}

class TrueCountProblem {
  const TrueCountProblem({
    required this.running,
    required this.decksLeft,
    required this.totalDecks,
  });
  final int running, totalDecks;
  final double decksLeft;
  int answer(TrueCountRounding rounding, {double? estimate}) =>
      throw UnimplementedError(); // estimate: learner's decks left
}

class CountProblemGenerator {
  CountProblemGenerator(
    Random random, {
    required CountingSystem system,
    required int decks,
  });
  FlashProblem flash(DrillLevel level) => throw UnimplementedError();
  void recordFlash(Rank rank, bool ok) =>
      throw UnimplementedError(); // missed ranks draw 3x until right twice
  RunningCountProblem running(DrillLevel level) =>
      throw UnimplementedError(); // from level 4 the shoe and count carry over
  CountdownProblem countdown() =>
      throw UnimplementedError(); // one deck; start = initialRunningCount(1)
  TrueCountProblem trueCount(DrillLevel level) => throw UnimplementedError();
}

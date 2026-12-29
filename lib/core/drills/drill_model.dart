import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';

enum DrillId {
  cardFlash('Card flash', 'Card values at a glance'),
  runningCount('Running count', 'Keeping the count as cards go by'),
  deckCountdown('Deck countdown', 'Counting a whole deck, fast'),
  trueCount('True count', 'Decks left and dividing'),
  basicStrategy('Basic strategy', 'The right play for every hand'),
  deviations('Deviations', 'When the count changes the play');

  const DrillId(this.title, this.trains);
  final String title, trains;
}

/// One table for all drills. Unused fields stay null.
class DrillLevel {
  const DrillLevel(
    this.number,
    this.summary, {
    required this.items,
    required this.pass,
    this.maxMedian,
    this.answerLimit,
    this.perFlash = 1,
    this.cardsPerItem = 1,
    this.interval,
    this.target,
  });
  final int number; // from 1
  final String summary;
  final int items; // questions in a run
  final int pass; // correct answers needed
  final Duration? maxMedian; // half the answers must be this fast
  final Duration? answerLimit; // per question
  final int perFlash, cardsPerItem;
  final Duration? interval; // between flashes
  final Duration? target; // whole-run time, countdown only

  /// Something here depends on speed, so it changes for self-paced runs.
  bool get timed =>
      maxMedian != null ||
      answerLimit != null ||
      interval != null ||
      target != null;
}

const Map<DrillId, List<DrillLevel>> drillLevels = {
  DrillId.cardFlash: [
    DrillLevel(1, 'Learn the values', items: 30, pass: 27),
    DrillLevel(
      2,
      'Faster answers',
      items: 40,
      pass: 38,
      maxMedian: Duration(milliseconds: 1200),
    ),
    DrillLevel(
      3,
      'Beat the limit',
      items: 50,
      pass: 48,
      answerLimit: Duration(milliseconds: 1500),
    ),
    DrillLevel(
      4,
      'Pairs, net count',
      items: 40,
      pass: 38,
      maxMedian: Duration(milliseconds: 1800),
      perFlash: 2,
      cardsPerItem: 2,
    ),
  ],
  DrillId.runningCount: [
    DrillLevel(
      1,
      '10 cards, one at a time',
      items: 10,
      pass: 8,
      cardsPerItem: 10,
      perFlash: 1,
      interval: Duration(milliseconds: 1500),
    ),
    DrillLevel(
      2,
      '20 cards, faster',
      items: 10,
      pass: 8,
      cardsPerItem: 20,
      perFlash: 1,
      interval: Duration(milliseconds: 1000),
    ),
    DrillLevel(
      3,
      '20 cards in pairs',
      items: 10,
      pass: 8,
      cardsPerItem: 20,
      perFlash: 2,
      interval: Duration(milliseconds: 1500),
    ),
    DrillLevel(
      4,
      '30 cards in pairs, faster',
      items: 10,
      pass: 9,
      cardsPerItem: 30,
      perFlash: 2,
      interval: Duration(milliseconds: 1000),
    ),
    DrillLevel(
      5,
      '36 cards in threes',
      items: 10,
      pass: 9,
      cardsPerItem: 36,
      perFlash: 3,
      interval: Duration(milliseconds: 1000),
    ),
  ],
  DrillId.deckCountdown: [
    DrillLevel(1, 'No time limit', items: 1, pass: 1, cardsPerItem: 51),
    DrillLevel(
      2,
      'Under 60 seconds',
      items: 1,
      pass: 1,
      cardsPerItem: 51,
      target: Duration(seconds: 60),
    ),
    DrillLevel(
      3,
      'Under 45 seconds',
      items: 1,
      pass: 1,
      cardsPerItem: 51,
      target: Duration(seconds: 45),
    ),
    DrillLevel(
      4,
      'Under 30 seconds',
      items: 1,
      pass: 1,
      cardsPerItem: 51,
      target: Duration(seconds: 30),
    ),
  ],
  DrillId.trueCount: [
    DrillLevel(1, 'Whole decks, exact division', items: 20, pass: 18),
    DrillLevel(2, 'Rounding down', items: 20, pass: 18),
    DrillLevel(3, 'Negative counts too', items: 20, pass: 18),
    DrillLevel(4, 'Half decks', items: 20, pass: 18),
    DrillLevel(
      5,
      'Read the discard tray',
      items: 20,
      pass: 17,
      maxMedian: Duration(seconds: 6),
    ),
  ],
  DrillId.basicStrategy: [
    DrillLevel(1, 'Hard hands', items: 40, pass: 38),
    DrillLevel(2, 'Soft hands', items: 40, pass: 38),
    DrillLevel(3, 'Pairs', items: 40, pass: 38),
    DrillLevel(4, 'All hands', items: 40, pass: 39),
    DrillLevel(
      5,
      'All hands, 4 seconds each',
      items: 40,
      pass: 40,
      answerLimit: Duration(seconds: 4),
    ),
  ],
  DrillId.deviations: [
    DrillLevel(1, 'The first five', items: 30, pass: 27),
    DrillLevel(2, 'Illustrious 18', items: 30, pass: 27),
    DrillLevel(3, 'Fab 4 surrenders', items: 30, pass: 27),
    DrillLevel(4, 'Mixed with basic hands', items: 30, pass: 27),
    DrillLevel(
      5,
      'Work out the true count too',
      items: 30,
      pass: 27,
      maxMedian: Duration(seconds: 7),
    ),
  ],
};

class DrillResult {
  const DrillResult({
    required this.id,
    required this.variant,
    required this.level,
    required this.correct,
    required this.attempts,
    required this.bestStreak,
    required this.elapsed,
    this.median,
    required this.completed,
    required this.qualified,
    required this.at,
  });
  final DrillId id;
  final String variant; // drillVariant(...)
  final int level; // 0 = custom
  final int correct, attempts, bestStreak;
  final Duration elapsed;
  final Duration? median;
  final bool completed; // ended early: false; never a best, never qualifies
  final bool qualified;
  final DateTime at;
  double get accuracy =>
      attempts == 0 ? 0 : correct / attempts; // 0 when attempts is 0

  /// Accuracy first, then the time: the whole run for the countdown, the median
  /// for the others. For results of the same drill and level.
  bool beats(DrillResult other) {
    if (accuracy != other.accuracy) return accuracy > other.accuracy;
    if (id == DrillId.deckCountdown) return elapsed < other.elapsed;
    final mine = median, theirs = other.median;
    return mine != null && (theirs == null || mine < theirs);
  }

  Map<String, Object?> toJson() => {
    'id': id.name,
    'variant': variant,
    'level': level,
    'correct': correct,
    'attempts': attempts,
    'bestStreak': bestStreak,
    'elapsedMs': elapsed.inMilliseconds,
    'medianMs': median?.inMilliseconds,
    'completed': completed,
    'qualified': qualified,
    'at': at.toIso8601String(),
  };
  static DrillResult? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = DrillId.values.asNameMap()[json['id']];
    final at = json['at'] is String
        ? DateTime.tryParse(json['at'] as String)
        : null;
    final variant = json['variant'];
    final numbers = [
      for (final k in [
        'level',
        'correct',
        'attempts',
        'bestStreak',
        'elapsedMs',
      ])
        json[k],
    ];
    if (id == null ||
        at == null ||
        variant is! String ||
        numbers.any((n) => n is! int || n < 0)) {
      return null;
    }
    final [level, correct, attempts, bestStreak, elapsed] = numbers.cast<int>();
    if (correct > attempts) return null;
    final median = json['medianMs'];
    return DrillResult(
      id: id,
      variant: variant,
      level: level,
      correct: correct,
      attempts: attempts,
      bestStreak: bestStreak,
      elapsed: Duration(milliseconds: elapsed),
      median: median is int && median >= 0
          ? Duration(milliseconds: median)
          : null,
      completed: json['completed'] == true,
      qualified: json['qualified'] == true,
      at: at,
    );
  } // null if unusable
}

/// '96%'. Rounded down, so that only a perfect score reads 100%.
String percent(double share) => '${(share * 100 + 1e-9).floor()}%';

/// '1.2 s', or '30 s' for whole seconds when [short]. Rounded up, so that a time
/// over its goal never reads as the goal.
String formatSeconds(Duration d, {bool short = false}) {
  final tenths = (d.inMilliseconds + 99) ~/ 100;
  return short && tenths % 10 == 0
      ? '${tenths ~/ 10} s'
      : '${tenths ~/ 10}.${tenths % 10} s';
}

/// Scoring shared by every drill. A self-paced run is scored on accuracy only.
class DrillSession {
  DrillSession({required this.id, required this.level, required this.variant});
  final DrillId id;
  final DrillLevel level;
  final String variant;
  final List<Duration> _times = [];
  int _correct = 0, _streak = 0, _bestStreak = 0;
  int get correct => _correct;
  int get attempts => _times.length;
  int get streak => _streak;
  int get bestStreak => _bestStreak;
  void record(bool ok, Duration taken) {
    _times.add(taken);
    if (ok) _correct++;
    _streak = ok ? _streak + 1 : 0;
    if (_streak > _bestStreak) _bestStreak = _streak;
  }

  /// The shortest time that at least half of the answers kept to. Goals ask for
  /// just that, so the middle two are not averaged.
  Duration? get _median {
    if (_times.isEmpty) return null;
    final sorted = [..._times]..sort();
    return sorted[(sorted.length - 1) ~/ 2];
  }

  DrillResult finish({
    required DateTime at,
    required Duration elapsed,
    required bool completed,
  }) {
    final median = _median;
    final timed = !isSelfPaced(variant);
    final maxMedian = timed ? level.maxMedian : null;
    final target = timed ? level.target : null;
    // Whole milliseconds, as times are kept and shown.
    bool within(Duration? time, Duration? goal) =>
        goal == null ||
        (time != null && time.inMilliseconds <= goal.inMilliseconds);
    return DrillResult(
      id: id,
      variant: variant,
      level: level.number,
      correct: correct,
      attempts: attempts,
      bestStreak: bestStreak,
      elapsed: elapsed,
      median: median,
      completed: completed,
      at: at,
      qualified:
          completed &&
          level.number > 0 &&
          correct >= level.pass &&
          within(median, maxMedian) &&
          within(elapsed, target),
    );
  }
}

/// The rules a deviation run is played under. The Fab 4 are surrenders, so
/// level 3 always allows surrender.
GameRules deviationRules(DrillLevel level, GameRules rules) =>
    level.number == 3 ? rules.copyWith(lateSurrender: true) : rules;

/// Counting drills vary by system, decision drills by rules. selfPaced adds a
/// suffix so screen-reader runs keep separate bests. The true count drill uses
/// Hi-Lo when [system] has no true count. Pass the [level], because it can
/// change the rules: see [deviationRules].
String drillVariant(
  DrillId id, {
  required CountingSystem system,
  required GameRules rules,
  DrillLevel? level,
  bool selfPaced = false,
}) {
  final base = switch (id) {
    DrillId.trueCount when !system.usesTrueCount => CountingSystem.hiLo.name,
    DrillId.cardFlash ||
    DrillId.runningCount ||
    DrillId.deckCountdown ||
    DrillId.trueCount => system.name,
    DrillId.deviations when level != null => deviationRules(
      level,
      rules,
    ).statKey,
    DrillId.basicStrategy || DrillId.deviations => rules.statKey,
  };
  return selfPaced ? '$base$_selfSuffix' : base;
}

const _selfSuffix = '-self';

/// Whether [variant] is for runs without time goals, for screen readers.
bool isSelfPaced(String variant) => variant.endsWith(_selfSuffix);

enum SkillStatus { fresh, learning, proficient, mastered }

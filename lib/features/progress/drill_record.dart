import 'dart:math';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/state/stores.dart';

/// 'A word' for 1, otherwise the plural.
String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

typedef Trend = ({List<double> values, String end, String summary});

/// What the progress page says about one drill, for the counting system or the
/// rules in use now. Self-paced and timed runs are read together.
class DrillRecord {
  DrillRecord._(this.id, this.runs, this.count, this.passed, this._best);

  factory DrillRecord.read(StatsStore stats, AppSettings settings, DrillId id) {
    // The first entry covers runs outside the levels, such as reviews.
    final variants = {
      for (final level in [null, ...drillLevels[id]!])
        level?.number ?? 0: [
          for (final selfPaced in [false, true])
            drillVariant(
              id,
              system: settings.system,
              rules: settings.rules,
              level: level,
              selfPaced: selfPaced,
            ),
        ],
    };
    var passed = 0, count = 0;
    DrillResult? best;
    for (final MapEntry(key: level, value: keys) in variants.entries) {
      for (final v in keys) {
        count += stats.runs(id, v, level);
        if (level == 0) continue;
        final status = stats.status(id, v, level);
        if (status == SkillStatus.proficient ||
            status == SkillStatus.mastered) {
          passed = level;
        }
        final b = stats.best(id, v, level);
        if (b == null) continue;
        if (best == null || b.level > best.level || b.beats(best)) best = b;
      }
    }
    final runs = [
      for (final r in stats.history(id: id, limit: 300))
        if ((variants[r.level]?.contains(r.variant) ?? false) && r.attempts > 0)
          r,
    ];
    return DrillRecord._(id, runs, max(count, runs.length), passed, best);
  }

  static const minTrend = 5, maxTrend = 20;

  final DrillId id;
  final List<DrillResult> runs; // newest first, runs ended early included
  final int count; // every run so far; [runs] holds only the kept ones
  final int passed; // highest level passed, 0 for none
  final DrillResult? _best; // at the highest level finished

  bool get tried => count > 0 || _best != null;

  String get levelText => passed == 0
      ? 'No level passed yet'
      : 'Passed level $passed of ${drillLevels[id]!.length}';

  String? get bestText => switch (_best) {
    null => null,
    final b => '${_score(b)}, level ${b.level}',
  };

  String? get lastText {
    final last = runs.firstOrNull;
    if (last == null) return null;
    return [
      _score(last),
      last.level == 0 ? 'review' : 'level ${last.level}',
      if (!last.completed) 'ended early',
    ].join(', ');
  }

  static String _score(DrillResult r) {
    if (r.id != DrillId.deckCountdown) return percent(r.accuracy);
    return r.correct > 0 ? formatSeconds(r.elapsed) : 'Count was off';
  }

  /// Accuracy per run, or seconds per exact count for the deck countdown.
  /// Null until there are [minTrend] runs to draw.
  Trend? get trend {
    final timed = id == DrillId.deckCountdown;
    final shown = [
      for (final r in runs)
        if (!timed || (r.completed && r.correct > 0)) r,
    ].take(maxTrend).toList().reversed.toList();
    if (shown.length < minTrend) return null;
    final first = shown.first, last = shown.last;
    final change = 'from ${_score(first)} to ${_score(last)}';
    if (!timed) {
      return (
        values: [for (final r in shown) r.accuracy],
        end: _score(last),
        summary: 'Accuracy over ${shown.length} runs, $change',
      );
    }
    final slowest = shown
        .map((r) => r.elapsed.inMilliseconds)
        .reduce((a, b) => a > b ? a : b);
    return (
      values: [
        for (final r in shown)
          slowest == 0 ? 0 : r.elapsed.inMilliseconds / slowest,
      ],
      end: _score(last),
      summary:
          'Time over ${shown.length} exact counts, $change. Lower is faster',
    );
  }
}

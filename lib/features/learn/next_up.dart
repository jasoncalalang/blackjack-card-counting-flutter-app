import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/state/stores.dart';

/// One suggestion for what to do next.
sealed class NextUp {
  const NextUp();
}

class NextLesson extends NextUp {
  const NextLesson(this.lesson);
  final Lesson lesson;
}

class NextDrill extends NextUp {
  const NextDrill(this.args, {this.after});
  final DrillArgs args;
  final Lesson? after; // the lesson this drill follows
}

class NextTable extends NextUp {
  const NextTable(this.preset);
  final TablePreset preset;
}

/// The lesson under way that was used last, or null. Optional lessons count
/// once started. A lesson that was opened but never left its first step has not
/// been started: that may have been just a look.
Lesson? startedLesson(List<Lesson> lessons, ProgressStore progress) {
  Lesson? latest;
  DateTime? latestUse;
  for (final lesson in lessons) {
    final p = progress.of(lesson.id);
    if (p.stepId == null || p.completed) continue;
    if (p.furthest == lesson.steps.first.id) continue;
    final use = p.usedAt;
    if (latest == null ||
        (use != null && (latestUse == null || use.isAfter(latestUse)))) {
      latest = lesson;
      latestUse = use;
    }
  }
  return latest;
}

/// The first unfinished core lesson after the furthest finished one, then any
/// that were passed over. Null when the course is finished.
Lesson? nextCoreLesson(List<Lesson> lessons, ProgressStore progress) {
  final core = [
    for (final lesson in lessons)
      if (!lesson.optional) lesson,
  ];
  bool done(Lesson l) => progress.of(l.id).completed;
  final furthest = core.lastIndexWhere(done);
  for (final lesson in [...core.skip(furthest + 1), ...core]) {
    if (!done(lesson)) return lesson;
  }
  return null;
}

/// First match wins: a started lesson; the next core lesson, unless the drill
/// linked from the lesson before it is still untouched; the lowest drill level
/// not yet proficient; the next table stage.
NextUp nextUp({
  required List<Lesson> lessons,
  required ProgressStore progress,
  required StatsStore stats,
  required AppSettings settings,
}) {
  if (startedLesson(lessons, progress) case final lesson?) {
    return NextLesson(lesson);
  }
  // Timed and self-paced runs both count.
  SkillStatus status(DrillId id, DrillLevel level, [CountingSystem? system]) {
    final both = [
      for (final selfPaced in [false, true])
        stats.status(
          id,
          drillVariant(
            id,
            system: system ?? settings.system,
            rules: settings.rules,
            level: level,
            selfPaced: selfPaced,
          ),
          level.number,
        ),
    ];
    return both.reduce((a, b) => a.index > b.index ? a : b);
  }

  if (nextCoreLesson(lessons, progress) case final lesson?) {
    final at = lessons.indexOf(lesson);
    final before = at > 0 ? lessons[at - 1] : null;
    if (before != null && progress.of(before.id).completed) {
      for (final link in before.links) {
        final drill = link.drill;
        if (drill == null) continue;
        if (!_usable(drill.id, drill.system ?? settings.system)) continue;
        final level = drillLevels[drill.id]![(drill.level ?? 1) - 1];
        if (status(drill.id, level, drill.system) == SkillStatus.fresh) {
          return NextDrill(drill, after: before);
        }
        break;
      }
    }
    return NextLesson(lesson);
  }

  (DrillId, int)? lowest;
  for (final id in const [
    DrillId.cardFlash,
    DrillId.runningCount,
    DrillId.trueCount,
    DrillId.basicStrategy,
    DrillId.deviations,
  ]) {
    if (!_usable(id, settings.system)) continue;
    for (final level in drillLevels[id] ?? const <DrillLevel>[]) {
      // Fab 4 questions need a table that offers surrender.
      if (id == DrillId.deviations &&
          level.number == 3 &&
          !settings.rules.lateSurrender) {
        continue;
      }
      final known = status(id, level);
      if (known == SkillStatus.proficient || known == SkillStatus.mastered) {
        continue;
      }
      if (lowest == null || level.number < lowest.$2) {
        lowest = (id, level.number);
      }
      break;
    }
  }
  if (lowest case (final id, final level)) {
    return NextDrill(DrillArgs(id, level: level));
  }

  final table = stats.table;
  return NextTable(switch (table) {
    TableStats(rounds: < 10) => TablePreset.followAlong,
    TableStats(checks: < 10) => TablePreset.count,
    TableStats(bets: < 30) => TablePreset.bet,
    _ => TablePreset.full,
  });
}

/// True counts need a balanced system, and the index plays are Hi-Lo only.
bool _usable(DrillId id, CountingSystem system) => switch (id) {
  DrillId.trueCount => system.usesTrueCount,
  DrillId.deviations => system == CountingSystem.hiLo,
  _ => true,
};

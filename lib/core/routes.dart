import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';

abstract final class AppRoutes {
  static const shell = '/';
  static const lesson = '/lesson'; // LessonArgs
  static const drill = '/drill'; // DrillArgs
  static const table = '/table'; // TableArgs or TablePreset; null for custom
  static const counter = '/counter';
  static const reference = '/reference'; // ReferenceArgs
  static const settings = '/settings';
  static const about = '/about';
}

enum TablePreset {
  playOnly('Just play'),
  followAlong('Follow along'),
  count('Keep the count'),
  bet('Size your bets'),
  full('Full practice'),
  custom('Your own setup');

  const TablePreset(this.title);
  final String title;
}

class TableArgs {
  const TableArgs(this.preset, {this.system, this.deviations = false});
  final TablePreset preset;
  final CountingSystem? system; // overrides the setting at this table

  /// The coach includes the plays that depend on the count, whatever the
  /// stage says.
  final bool deviations;
}

class LessonArgs {
  const LessonArgs(this.lessonId, {this.quizOnly = false, this.steps = false});
  final String lessonId;
  final bool quizOnly;
  final bool steps; // open the steps even when only the quiz is left
}

class DrillArgs {
  const DrillArgs(this.id, {this.level, this.system, this.focus = const []});
  final DrillId id;
  final int? level; // null: show setup
  final CountingSystem? system; // overrides the setting for this run
  final List<String> focus; // cell keys to review, basicStrategy only
}

enum ReferenceTab { strategy, systems, deviations, glossary }

class ReferenceArgs {
  const ReferenceArgs({
    this.tab = ReferenceTab.strategy,
    this.cell,
    this.rules,
    this.term,
  });
  final ReferenceTab tab;
  final String? cell; // cellKey to highlight
  final GameRules? rules; // for the strategy charts, instead of the setting
  final String? term; // glossary id to open
}

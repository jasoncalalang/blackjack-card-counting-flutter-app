import 'package:flutter/foundation.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/state/key_value_store.dart';

/// All stores: change memory and notify at once, then save in the background.
class SettingsStore extends ChangeNotifier {
  // STUB(state-persistence): in memory only, nothing is saved or loaded yet.
  SettingsStore(KeyValueStore store);
  final ValueNotifier<bool> _saveFailed = ValueNotifier(false);
  AppSettings _value = const AppSettings();
  AppSettings get value => _value;
  bool get recovered => false;
  ValueListenable<bool> get saveFailed => _saveFailed;
  Future<void> load() async {}
  Future<void> retrySave() async {}
  void update(AppSettings Function(AppSettings current) change) {
    _value = change(_value);
    notifyListeners();
  }
}

class LessonProgress {
  const LessonProgress({
    this.stepId,
    this.quizBest = 0,
    this.attempts = 0,
    this.completedAt,
  });
  final String? stepId; // null: not started; 'quiz' = at the quiz
  final int quizBest, attempts;
  final DateTime? completedAt;
  bool get completed => completedAt != null;
}

class ProgressStore extends ChangeNotifier {
  // STUB(state-persistence): in memory only, nothing is saved or loaded yet.
  ProgressStore(KeyValueStore store, {required this.now});
  final DateTime Function() now;
  final ValueNotifier<bool> _saveFailed = ValueNotifier(false);
  final Map<String, LessonProgress> _lessons = {};
  bool get recovered => false;
  ValueListenable<bool> get saveFailed => _saveFailed;
  Future<void> load() async {}
  Future<void> retrySave() async {}
  LessonProgress of(String lessonId) =>
      _lessons[lessonId] ?? const LessonProgress();
  void setStep(String lessonId, String stepId) {
    final p = of(lessonId);
    _lessons[lessonId] = LessonProgress(
      stepId: stepId,
      quizBest: p.quizBest,
      attempts: p.attempts,
      completedAt: p.completedAt,
    );
    notifyListeners();
  }

  void recordQuiz(
    String lessonId, {
    required int correct,
    required bool passed,
  }) {
    final p = of(lessonId);
    _lessons[lessonId] = LessonProgress(
      stepId: p.stepId,
      quizBest: correct > p.quizBest ? correct : p.quizBest,
      attempts: p.attempts + 1,
      completedAt: p.completedAt ?? (passed ? now() : null),
    );
    notifyListeners();
  } // never clears completion

  Future<void> clear() async {
    _lessons.clear();
    notifyListeners();
  }
}

class CellRecord {
  const CellRecord(
    this.cell, {
    this.right = 0,
    this.wrong = 0,
    this.recent = '',
  });
  final String cell;
  final int right, wrong;
  final String recent; // last 5, '1' right, '0' wrong, newest last
}

class TableStats {
  const TableStats({
    this.rounds = 0,
    this.hands = 0,
    this.decisions = 0,
    this.correct = 0,
    this.checks = 0,
    this.checksExact = 0,
    this.checksClose = 0,
    this.bets = 0,
    this.betsGood = 0,
    this.bankroll = startingBankroll,
  });
  final int rounds,
      hands,
      decisions,
      correct,
      checks,
      checksExact,
      checksClose,
      bets,
      betsGood;
  final Cents bankroll;
}

class StatsStore extends ChangeNotifier {
  // STUB(state-persistence): in memory only, nothing is saved or loaded yet.
  StatsStore(KeyValueStore store);
  final ValueNotifier<bool> _saveFailed = ValueNotifier(false);
  final List<DrillResult> _drills = [];
  bool get recovered => false;
  ValueListenable<bool> get saveFailed => _saveFailed;
  Future<void> load() async {}
  Future<void> retrySave() async {}
  void addDrill(DrillResult result) {
    _drills.insert(0, result);
    notifyListeners();
  } // newest 300 kept; bests and qualified days kept separately

  DrillResult? best(DrillId id, String variant, int level) =>
      null; // completed runs only
  List<DrillResult> history({DrillId? id, int limit = 20}) => _drills
      .where((r) => id == null || r.id == id)
      .take(limit)
      .toList(); // newest first
  SkillStatus status(DrillId id, String variant, int level) =>
      SkillStatus.fresh;
  int levelReached(DrillId id, String variant) =>
      0; // highest proficient level, 0 = none
  void recordCell(String rulesKey, String cell, bool ok) {}
  double weakness(String rulesKey, String cell) =>
      0.5; // 0 strong .. 1 weak; unseen 0.5
  List<CellRecord> mostMissed(String rulesKey, {int limit = 10}) =>
      const []; // only with a recent miss
  TableStats get table => const TableStats();
  void addRound({
    required int hands,
    required int decisions,
    required int correct,
    required Cents bankroll,
    BetGrade? bet,
  }) {}
  void addCountCheck({required bool exact, required bool close}) {}
  void resetBankroll() {}
  Future<void> clear() async {
    _drills.clear();
    notifyListeners();
  }
}

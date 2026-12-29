import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/state/json_document.dart';
import 'package:ace_count/state/key_value_store.dart';

/// All stores: change memory and notify at once, then save in the background.
/// Await [load] before making changes.
abstract class _SavedStore<T> extends ChangeNotifier {
  _SavedStore(this._document) : _state = _document.fallback();
  final JsonDocument<T> _document;
  final ValueNotifier<bool> _saveFailed = ValueNotifier(false);
  T _state;
  bool _dirty = false, _erase = false, _disposed = false;
  Future<void>? _saving;

  /// Changes made since a [load] that could not read the store. They are made
  /// again on the saved data once it can be read.
  List<void Function()>? _unmerged;

  /// The saved data has not been read yet, so [_state] may lack it.
  bool get unread => _unmerged != null;

  /// Tries once more to read what [load] could not. Does nothing when nothing
  /// is missing.
  Future<void> readAgain() async {
    await _saving;
    final changes = _unmerged;
    if (changes == null || _erase) return;
    // Changes made since then are waiting to be saved with the old data.
    if (changes.isNotEmpty) return retrySave();
    await _catchUp();
  }

  /// Saved data could not be read, so the store started again from defaults.
  bool get recovered => _document.recovered;

  /// True while the newest state is known not to be stored.
  ValueListenable<bool> get saveFailed => _saveFailed;

  Future<void> load() async {
    await _saving;
    _state = await _document.load();
    _unmerged = _document.unread ? [] : null;
    if (!_disposed) notifyListeners();
  }

  /// Saves the current state again and completes when that is done.
  Future<void> retrySave() => _save();

  /// Makes [change] to the state, tells listeners and saves.
  Future<void> _apply(void Function() change) {
    change();
    _unmerged?.add(change);
    notifyListeners();
    return _save();
  }

  /// Reads the saved data that an earlier [load] missed, so that a save does
  /// not replace it. False when it still cannot be read.
  Future<bool> _catchUp() async {
    final saved = await _document.load();
    final changes = _unmerged;
    if (changes == null || _erase) return true; // reset meanwhile
    if (_document.unread) return false;
    _state = saved;
    _unmerged = null;
    for (final change in changes) {
      change();
    }
    if (!_disposed) notifyListeners();
    return true;
  }

  Future<void> _reset() {
    _state = _document.fallback();
    _unmerged = null;
    _erase = true;
    notifyListeners();
    return _save();
  }

  /// Changes made while a save runs are stored together by one further save.
  Future<void> _save() {
    _dirty = true;
    return _saving ??= _drain();
  }

  Future<void> _drain() async {
    await null; // lets changes made in the same turn share a write
    var ok = true;
    while (_dirty) {
      _dirty = false;
      if (_unmerged != null && !await _catchUp()) {
        ok = false;
        continue;
      }
      if (_erase) {
        ok = await _document.reset(_state);
        if (ok) _erase = false;
      } else {
        ok = await _document.save(_state);
      }
    }
    _saving = null;
    if (!_disposed) _saveFailed.value = !ok;
  }

  @override
  void dispose() {
    _disposed = true;
    _saveFailed.dispose();
    super.dispose();
  }
}

Map<Object?, Object?> _map(Object? json) =>
    json is Map ? json : throw const FormatException('expected an object');

int _count(Object? json, {int? max}) {
  if (json is! int || json < 0) return 0;
  return max != null && json > max ? max : json;
}

class SettingsStore extends _SavedStore<AppSettings> {
  SettingsStore(KeyValueStore store)
    : super(
        JsonDocument(
          store: store,
          key: 'ace_count.settings',
          version: 1,
          fallback: AppSettings.new,
          decode: (json) => AppSettings.fromJson(_map(json)),
          encode: (value) => value.toJson(),
        ),
      );
  AppSettings get value => _state;
  void update(AppSettings Function(AppSettings current) change) {
    if (identical(change(_state), _state)) return;
    _apply(() => _state = change(_state));
  }
}

class LessonProgress {
  const LessonProgress({
    this.stepId,
    String? furthest,
    this.quizBest = 0,
    this.attempts = 0,
    this.completedAt,
    this.usedAt,
  }) : furthest = furthest ?? stepId;
  final String? stepId; // null: not started; 'quiz' = at the quiz
  final String? furthest; // the last step reached, also after going back
  final int quizBest, attempts;
  final DateTime? completedAt;

  /// The last move in the lesson. Opening it does not count. Null also for
  /// progress saved by version 1.0.0.
  final DateTime? usedAt;
  bool get completed => completedAt != null;

  Map<String, Object?> toJson() => {
    'step': stepId,
    'furthest': furthest,
    'quizBest': quizBest,
    'attempts': attempts,
    'completedAt': completedAt?.toIso8601String(),
    'usedAt': usedAt?.toIso8601String(),
  };
  static LessonProgress fromJson(Map<Object?, Object?> json) {
    final step = json['step'], furthest = json['furthest'];
    final completed = json['completedAt'], used = json['usedAt'];
    return LessonProgress(
      stepId: step is String ? step : null,
      furthest: furthest is String ? furthest : null,
      quizBest: _count(json['quizBest']),
      attempts: _count(json['attempts']),
      completedAt: completed is String ? DateTime.tryParse(completed) : null,
      usedAt: used is String ? DateTime.tryParse(used) : null,
    );
  }
}

class ProgressStore extends _SavedStore<Map<String, LessonProgress>> {
  ProgressStore(KeyValueStore store, {required this.now})
    : super(
        JsonDocument(
          store: store,
          key: 'ace_count.progress',
          version: 1,
          fallback: () => {},
          decode: (json) => {
            for (final MapEntry(:key, :value) in _map(json).entries)
              if (key is String && value is Map)
                key: LessonProgress.fromJson(value),
          },
          encode: (lessons) => {
            for (final MapEntry(:key, :value) in lessons.entries)
              key: value.toJson(),
          },
        ),
      );
  final DateTime Function() now;

  LessonProgress of(String lessonId) =>
      _state[lessonId] ?? const LessonProgress();

  /// Saves the place in a lesson. [order] lists the ids of its places from
  /// first to last, so that going back does not lose how far the learner was.
  ///
  /// [opening] is for the save a lesson makes by itself when it opens. It gives
  /// way to a saved place that could only be read later.
  void setStep(
    String lessonId,
    String stepId, {
    List<String> order = const [],
    bool opening = false,
  }) {
    final known = of(lessonId).stepId;
    if (known == stepId) return;
    final at = now();
    _apply(() {
      final p = of(lessonId);
      if (opening && p.stepId != known) return;
      final before = p.furthest;
      final ahead =
          before != null && order.indexOf(before) > order.indexOf(stepId);
      _state[lessonId] = LessonProgress(
        stepId: stepId,
        furthest: ahead ? before : stepId,
        quizBest: p.quizBest,
        attempts: p.attempts,
        completedAt: p.completedAt,
        usedAt: opening ? p.usedAt : at,
      );
    });
  }

  void recordQuiz(
    String lessonId, {
    required int correct,
    required bool passed,
  }) {
    final at = now();
    _apply(() {
      final p = of(lessonId);
      _state[lessonId] = LessonProgress(
        stepId: p.stepId,
        furthest: p.furthest,
        quizBest: correct > p.quizBest ? correct : p.quizBest,
        attempts: p.attempts + 1,
        completedAt: p.completedAt ?? (passed ? at : null),
        usedAt: at,
      );
    });
  } // never clears completion

  Future<void> clear() => _reset();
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

  static const _kept = 5;
  int get _recentMisses => '0'.allMatches(recent).length;

  CellRecord _add(bool ok) {
    final all = '$recent${ok ? 1 : 0}';
    return CellRecord(
      cell,
      right: right + (ok ? 1 : 0),
      wrong: wrong + (ok ? 0 : 1),
      recent: all.length > _kept ? all.substring(all.length - _kept) : all,
    );
  }

  Map<String, Object?> toJson() => {
    'right': right,
    'wrong': wrong,
    'recent': recent,
  };
  static CellRecord fromJson(String cell, Map<Object?, Object?> json) {
    final recent = json['recent'];
    return CellRecord(
      cell,
      right: _count(json['right']),
      wrong: _count(json['wrong']),
      recent: recent is String && RegExp(r'^[01]{0,5}$').hasMatch(recent)
          ? recent
          : '',
    );
  }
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

  TableStats _copyWith({
    int? rounds,
    int? hands,
    int? decisions,
    int? correct,
    int? checks,
    int? checksExact,
    int? checksClose,
    int? bets,
    int? betsGood,
    Cents? bankroll,
  }) => TableStats(
    rounds: rounds ?? this.rounds,
    hands: hands ?? this.hands,
    decisions: decisions ?? this.decisions,
    correct: correct ?? this.correct,
    checks: checks ?? this.checks,
    checksExact: checksExact ?? this.checksExact,
    checksClose: checksClose ?? this.checksClose,
    bets: bets ?? this.bets,
    betsGood: betsGood ?? this.betsGood,
    bankroll: bankroll ?? this.bankroll,
  );

  Map<String, Object?> toJson() => {
    'rounds': rounds,
    'hands': hands,
    'decisions': decisions,
    'correct': correct,
    'checks': checks,
    'checksExact': checksExact,
    'checksClose': checksClose,
    'bets': bets,
    'betsGood': betsGood,
    'bankroll': bankroll,
  };
  static TableStats fromJson(Object? json) {
    if (json is! Map) return const TableStats();
    final decisions = _count(json['decisions']);
    final checks = _count(json['checks']);
    final bets = _count(json['bets']);
    final bankroll = json['bankroll'];
    return TableStats(
      rounds: _count(json['rounds']),
      hands: _count(json['hands']),
      decisions: decisions,
      correct: _count(json['correct'], max: decisions),
      checks: checks,
      checksExact: _count(json['checksExact'], max: checks),
      checksClose: _count(json['checksClose'], max: checks),
      bets: bets,
      betsGood: _count(json['betsGood'], max: bets),
      bankroll: bankroll is int && bankroll >= 0 ? bankroll : startingBankroll,
    );
  }
}

/// What is remembered about one drill level after its runs leave the history.
class _Skill {
  DrillResult? best;

  /// Runs with at least one answer, ended early or not.
  int runs = 0;

  /// The first two local days with a qualified run; two are enough to master.
  final List<String> days = [];

  void add(DrillResult r) {
    if (r.attempts > 0) runs++;
    if (!r.completed) return;
    final old = best;
    if (old == null || r.beats(old)) best = r;
    if (!r.qualified || r.level == 0 || days.length == 2) return;
    final at = r.at.toLocal();
    final day = '${at.year}-${at.month}-${at.day}';
    if (!days.contains(day)) days.add(day);
  }

  Map<String, Object?> toJson() => {
    'best': best?.toJson(),
    'days': days,
    'runs': runs,
  };

  /// [known]: the runs in the history, for data saved by version 1.0.0, which
  /// did not count them. An entry is only made by a run, so there was at least
  /// one, even when the history no longer has it.
  static _Skill fromJson(Map<Object?, Object?> json, {required int known}) {
    final skill = _Skill()..runs = max(1, max(known, _count(json['runs'])));
    final best = DrillResult.fromJson(json['best']);
    if (best != null && best.completed) skill.best = best;
    if (json['days'] case final List<Object?> days) {
      skill.days.addAll(days.whereType<String>().toSet().take(2));
    }
    return skill;
  }
}

class _Stats {
  _Stats();
  static const maxDrills = 300;
  final List<DrillResult> drills = []; // newest first
  final Map<String, _Skill> skills = {};
  final Map<String, Map<String, CellRecord>> cells = {}; // by rules, then cell
  TableStats table = const TableStats();

  void addDrill(DrillResult result) {
    drills.insert(0, result);
    if (drills.length > maxDrills) drills.removeAt(_spare());
    (skills[_keyOf(result)] ??= _Skill()).add(result);
  }

  /// The oldest run of whatever has the most runs, so that practising one drill
  /// does not push the others out.
  int _spare() {
    final runs = <(DrillId, String), int>{};
    for (final r in drills) {
      runs.update((r.id, r.variant), (n) => n + 1, ifAbsent: () => 1);
    }
    final most = runs.values.reduce(max);
    return drills.lastIndexWhere((r) => runs[(r.id, r.variant)] == most);
  }

  static String _keyOf(DrillResult r) => skillKey(r.id, r.variant, r.level);
  static String skillKey(DrillId id, String variant, int level) =>
      '${id.name}/$variant/$level';

  Map<String, Object?> toJson() => {
    'drills': [for (final r in drills) r.toJson()],
    'skills': {
      for (final MapEntry(:key, :value) in skills.entries) key: value.toJson(),
    },
    'cells': {
      for (final MapEntry(key: rules, value: records) in cells.entries)
        rules: {for (final r in records.values) r.cell: r.toJson()},
    },
    'table': table.toJson(),
  };

  static _Stats fromJson(Object? json) {
    final data = _map(json);
    final stats = _Stats()..table = TableStats.fromJson(data['table']);
    if (data['drills'] case final List<Object?> drills) {
      stats.drills.addAll(
        drills.map(DrillResult.fromJson).nonNulls.take(maxDrills),
      );
    }
    final known = <String, int>{};
    for (final r in stats.drills) {
      if (r.attempts == 0) continue;
      known.update(_keyOf(r), (n) => n + 1, ifAbsent: () => 1);
    }
    if (data['skills'] case final Map<Object?, Object?> skills) {
      for (final MapEntry(:key, :value) in skills.entries) {
        if (key is String && value is Map) {
          stats.skills[key] = _Skill.fromJson(value, known: known[key] ?? 0);
        }
      }
    }
    if (data['cells'] case final Map<Object?, Object?> cells) {
      for (final MapEntry(key: rules, value: records) in cells.entries) {
        if (rules is! String || records is! Map) continue;
        stats.cells[rules] = {
          for (final MapEntry(:key, :value) in records.entries)
            if (key is String && value is Map)
              key: CellRecord.fromJson(key, value),
        };
      }
    }
    return stats;
  }
}

class StatsStore extends _SavedStore<_Stats> {
  StatsStore(KeyValueStore store)
    : super(
        JsonDocument(
          store: store,
          key: 'ace_count.stats',
          version: 1,
          fallback: _Stats.new,
          decode: _Stats.fromJson,
          encode: (stats) => stats.toJson(),
        ),
      );

  /// Go up by one when the chips, or all statistics and chips, are reset.
  int get chipResets => _chipResets;
  int get clears => _clears;
  int _chipResets = 0, _clears = 0;

  /// Keeps 300 runs. Bests, qualified days and the number of runs are kept
  /// separately.
  void addDrill(DrillResult result) => _apply(() => _state.addDrill(result));

  _Skill? _skill(DrillId id, String variant, int level) =>
      _state.skills[_Stats.skillKey(id, variant, level)];

  /// Completed runs with at least one right answer. Countdown: lowest time.
  /// Others: accuracy, then lowest median.
  DrillResult? best(DrillId id, String variant, int level) =>
      switch (_skill(id, variant, level)?.best) {
        final best? when best.correct > 0 => best,
        _ => null,
      };
  List<DrillResult> history({DrillId? id, int limit = 20}) => _state.drills
      .where((r) => id == null || r.id == id)
      .take(limit)
      .toList(); // newest first

  /// Every run with an answer, also those that have left the [history].
  int runs(DrillId id, String variant, int level) =>
      _skill(id, variant, level)?.runs ?? 0;
  SkillStatus status(DrillId id, String variant, int level) =>
      switch (_skill(id, variant, level)?.days.length) {
        null => SkillStatus.fresh,
        0 => SkillStatus.learning,
        1 => SkillStatus.proficient,
        _ => SkillStatus.mastered,
      };
  void recordCell(String rulesKey, String cell, bool ok) => _apply(() {
    final cells = _state.cells[rulesKey] ??= {};
    cells[cell] = (cells[cell] ?? CellRecord(cell))._add(ok);
  });

  /// 0 strong .. 1 weak; unseen 0.5. The share of misses in the last five
  /// answers, with each answer not given yet counting as half a miss.
  double weakness(String rulesKey, String cell) {
    final record = _state.cells[rulesKey]?[cell];
    if (record == null) return 0.5;
    final unseen = CellRecord._kept - record.recent.length;
    return (record._recentMisses + unseen / 2) / CellRecord._kept;
  }

  /// Only cells with a recent miss, most recent misses first.
  List<CellRecord> mostMissed(String rulesKey, {int limit = 10}) {
    final missed = [
      ...?_state.cells[rulesKey]?.values.where((r) => r._recentMisses > 0),
    ];
    missed.sort((a, b) {
      final recent = b._recentMisses.compareTo(a._recentMisses);
      if (recent != 0) return recent;
      final total = b.wrong.compareTo(a.wrong);
      return total != 0 ? total : a.cell.compareTo(b.cell);
    });
    return missed.take(limit).toList();
  }

  TableStats get table => _state.table;

  /// [net] is what the round won or lost, not the balance, so that it can be
  /// added to a balance that is only read later. A bet graded right or fine
  /// counts as good.
  void addRound({
    required int hands,
    required int decisions,
    required int correct,
    required Cents net,
    BetGrade? bet,
  }) => _apply(() {
    final t = table;
    _state.table = t._copyWith(
      rounds: t.rounds + 1,
      hands: t.hands + hands,
      decisions: t.decisions + decisions,
      correct: t.correct + correct,
      bets: t.bets + (bet == null ? 0 : 1),
      betsGood: t.betsGood + (bet == null || bet == BetGrade.off ? 0 : 1),
      bankroll: max(0, t.bankroll + net),
    );
  });

  /// [exact] and [close] are counted separately, just as they are passed.
  void addCountCheck({required bool exact, required bool close}) => _apply(() {
    final t = table;
    _state.table = t._copyWith(
      checks: t.checks + 1,
      checksExact: t.checksExact + (exact ? 1 : 0),
      checksClose: t.checksClose + (close ? 1 : 0),
    );
  });

  /// Completes when the new balance is saved, or could not be.
  Future<void> resetBankroll() {
    _chipResets++;
    return _apply(
      () => _state.table = table._copyWith(bankroll: startingBankroll),
    );
  }

  Future<void> clear() {
    _chipResets++;
    _clears++;
    return _reset();
  }
}

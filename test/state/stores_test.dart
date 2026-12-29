import 'dart:convert';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/state/stores.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingStore extends MemoryKeyValueStore {
  int writes = 0;
  @override
  Future<void> write(String key, String value) {
    writes++;
    return super.write(key, value);
  }
}

DrillResult _run({
  DrillId id = DrillId.cardFlash,
  String variant = 'hiLo',
  int level = 1,
  int correct = 28,
  int attempts = 30,
  int elapsedMs = 30000,
  int? medianMs = 900,
  bool completed = true,
  bool qualified = false,
  DateTime? at,
}) => DrillResult(
  id: id,
  variant: variant,
  level: level,
  correct: correct,
  attempts: attempts,
  bestStreak: 5,
  elapsed: Duration(milliseconds: elapsedMs),
  median: medianMs == null ? null : Duration(milliseconds: medianMs),
  completed: completed,
  qualified: qualified,
  at: at ?? DateTime(2026, 3, 1, 12),
);

String _doc(Object? data) => jsonEncode({'v': 1, 'data': data});

void main() {
  group('settings', () {
    test('change at once, notify, and survive a restart', () async {
      final kv = MemoryKeyValueStore();
      final store = SettingsStore(kv);
      await store.load();
      var notified = 0;
      store.addListener(() => notified++);
      store.update(
        (s) => s.copyWith(
          system: CountingSystem.ko,
          rules: s.rules.copyWith(hitSoft17: true),
          onboarded: true,
        ),
      );
      expect(store.value.system, CountingSystem.ko);
      expect(notified, 1);
      await pumpEventQueue();

      final again = SettingsStore(kv);
      await again.load();
      expect(again.value.toJson(), store.value.toJson());
      expect(again.recovered, isFalse);
      expect(kv.values.keys, ['ace_count.settings']);
    });

    test('returning the same settings writes nothing', () async {
      final kv = _CountingStore();
      final store = SettingsStore(kv)..update((s) => s);
      await pumpEventQueue();
      expect(kv.writes, 0);
      expect(store.value.onboarded, isFalse);
    });

    test('one bad field does not lose the others', () async {
      final store = SettingsStore(
        MemoryKeyValueStore({
          'ace_count.settings': _doc({'theme': 'dark', 'system': 'nope'}),
        }),
      );
      await store.load();
      expect(store.value.theme, AppThemeMode.dark);
      expect(store.value.system, CountingSystem.hiLo);
      expect(store.recovered, isFalse);
    });

    test('data of the wrong shape is a recovery', () async {
      final kv = MemoryKeyValueStore({'ace_count.settings': _doc([])});
      final store = SettingsStore(kv);
      await store.load();
      expect(store.recovered, isTrue);
      expect(kv.values, contains('ace_count.settings.backup'));
    });
  });

  group('saving', () {
    test('a failure is reported, memory stays, retry clears it', () async {
      final kv = MemoryKeyValueStore()..failWrites = true;
      final store = SettingsStore(kv);
      await store.load();
      final seen = <bool>[];
      store.saveFailed.addListener(() => seen.add(store.saveFailed.value));
      store.update((s) => s.copyWith(haptics: false));
      await pumpEventQueue();
      expect(store.saveFailed.value, isTrue);
      expect(store.value.haptics, isFalse);
      await store.retrySave();
      expect(store.saveFailed.value, isTrue);

      kv.failWrites = false;
      await store.retrySave();
      expect(seen, [true, false]);
      final again = SettingsStore(kv);
      await again.load();
      expect(again.value.haptics, isFalse);
    });

    test('changes in one turn share a write; later ones are kept', () async {
      final kv = _CountingStore();
      final store = StatsStore(kv);
      for (var i = 0; i < 10; i++) {
        store.recordCell('S17', 'c', true);
      }
      final saved = store.retrySave();
      await Future<void>.value();
      store.recordCell('S17', 'c', false); // while the first write runs
      await saved;
      await pumpEventQueue();
      expect(kv.writes, 2);
      final again = StatsStore(kv);
      await again.load();
      final record = again.mostMissed('S17').single;
      expect((record.right, record.wrong, record.recent), (10, 1, '11110'));
    });

    test('a failed first read loses neither old nor new results', () async {
      final kv = MemoryKeyValueStore();
      final old = StatsStore(kv);
      await old.load();
      old
        ..addDrill(_run(correct: 30))
        ..addRound(hands: 4, decisions: 9, correct: 8, net: -30000);
      await old.retrySave();

      kv.failReads = true;
      final store = StatsStore(kv);
      await store.load();
      store.addCountCheck(exact: true, close: false);
      await pumpEventQueue();
      expect(store.saveFailed.value, isTrue, reason: 'nothing overwritten');
      kv.failReads = false;
      store.addCountCheck(exact: true, close: false);
      await pumpEventQueue();
      expect(store.saveFailed.value, isFalse);

      final again = StatsStore(kv);
      await again.load();
      for (final s in [store, again]) {
        expect(s.history(), hasLength(1));
        expect((s.table.hands, s.table.bankroll), (4, 70000));
        expect(s.table.checks, 2);
      }
    });

    test('disposing during a save is safe', () async {
      final store = SettingsStore(MemoryKeyValueStore())
        ..update((s) => s.copyWith(haptics: false));
      store.dispose();
      await pumpEventQueue();
    });
  });

  group('progress', () {
    ProgressStore open(KeyValueStore kv, [DateTime? now]) =>
        ProgressStore(kv, now: () => now ?? DateTime(2026, 3, 1));

    test('step, quiz and completion are kept', () async {
      final kv = MemoryKeyValueStore();
      final store = open(kv);
      expect(store.of('l1').stepId, isNull);
      store.setStep('l1', 'a');
      store.recordQuiz('l1', correct: 3, passed: false);
      expect(store.of('l1').completed, isFalse);
      store.recordQuiz('l1', correct: 5, passed: true);
      await pumpEventQueue();

      final again = open(kv, DateTime(2027));
      await again.load();
      again.recordQuiz('l1', correct: 2, passed: false);
      again.recordQuiz('l1', correct: 4, passed: true);
      again.setStep('l1', 'b');
      final p = again.of('l1');
      expect(p.stepId, 'b');
      expect(p.quizBest, 5);
      expect(p.attempts, 4);
      expect(p.completedAt, DateTime(2026, 3, 1), reason: 'first completion');
    });

    test('the last move in a lesson is kept, opening it is none', () async {
      final kv = MemoryKeyValueStore();
      var now = DateTime(2026, 3, 1);
      final store = ProgressStore(kv, now: () => now);
      store.setStep('l1', 'a', opening: true);
      expect(store.of('l1').stepId, 'a');
      expect(store.of('l1').usedAt, isNull);
      store.setStep('l1', 'b');
      now = DateTime(2026, 3, 2);
      store.recordQuiz('l2', correct: 1, passed: false);
      await pumpEventQueue();
      final again = open(kv);
      await again.load();
      expect(again.of('l1').usedAt, DateTime(2026, 3, 1));
      expect(again.of('l2').usedAt, DateTime(2026, 3, 2));
    });

    test('bad entries are repaired one by one', () async {
      final store = open(
        MemoryKeyValueStore({
          'ace_count.progress': _doc({
            'good': {'step': 's', 'quizBest': 4},
            'odd': {'step': 3, 'quizBest': -1, 'completedAt': 'later'},
            'bad': 7,
          }),
        }),
      );
      await store.load();
      expect(store.recovered, isFalse);
      expect(store.of('good').stepId, 's');
      expect(store.of('good').quizBest, 4);
      expect(store.of('odd').stepId, isNull);
      expect(store.of('odd').quizBest, 0);
      expect(store.of('odd').completed, isFalse);
      expect(store.of('bad').stepId, isNull);
    });

    test('clear empties memory, storage and the backup', () async {
      final kv = MemoryKeyValueStore({'ace_count.progress': 'junk'});
      final store = open(kv);
      await store.load();
      expect(kv.values, contains('ace_count.progress.backup'));
      store.setStep('l1', 'a');
      await store.clear();
      expect(store.of('l1').stepId, isNull);
      expect(kv.values, {'ace_count.progress': _doc({})});
    });

    test('a failed clear is finished by retrySave', () async {
      final kv = MemoryKeyValueStore({'ace_count.progress': 'junk'});
      final store = open(kv);
      await store.load();
      kv.failWrites = true;
      await store.clear();
      expect(store.saveFailed.value, isTrue);
      kv.failWrites = false;
      await store.retrySave();
      expect(store.saveFailed.value, isFalse);
      expect(kv.values, {'ace_count.progress': _doc({})});
    });
  });

  group('drill statistics', () {
    const id = DrillId.cardFlash;

    test('mastery needs qualified runs on two local days', () {
      final store = StatsStore(MemoryKeyValueStore());
      SkillStatus status() => store.status(id, 'hiLo', 1);
      expect(status(), SkillStatus.fresh);
      store.addDrill(_run());
      expect(status(), SkillStatus.learning);
      store.addDrill(_run(qualified: true, at: DateTime(2026, 3, 1, 0, 5)));
      expect(status(), SkillStatus.proficient);
      store.addDrill(_run(qualified: true, at: DateTime(2026, 3, 1, 23, 55)));
      expect(status(), SkillStatus.proficient, reason: 'same day');
      store.addDrill(_run(qualified: true, at: DateTime(2026, 3, 2, 0, 5)));
      expect(status(), SkillStatus.mastered);
      store.addDrill(_run(correct: 0));
      expect(status(), SkillStatus.mastered, reason: 'never a demotion');
      expect(store.status(id, 'ko', 1), SkillStatus.fresh);
      expect(store.status(id, 'hiLo', 2), SkillStatus.fresh);
    });

    test('runs ended early and custom runs never qualify', () {
      final store = StatsStore(MemoryKeyValueStore())
        ..addDrill(
          _run(correct: 30, medianMs: 1, completed: false, qualified: true),
        )
        ..addDrill(_run(level: 0, qualified: true));
      expect(store.best(id, 'hiLo', 1), isNull);
      expect(store.status(id, 'hiLo', 1), SkillStatus.learning);
      expect(store.status(id, 'hiLo', 0), SkillStatus.learning);
      expect(store.best(id, 'hiLo', 0), isNotNull);
      expect(store.history(), hasLength(2));
    });

    test('best goes by accuracy, then the lowest median', () {
      final store = StatsStore(MemoryKeyValueStore());
      int? medianAfter(DrillResult r) {
        store.addDrill(r);
        return store.best(id, 'hiLo', 1)!.median?.inMilliseconds;
      }

      expect(medianAfter(_run(correct: 27, medianMs: null)), isNull);
      expect(medianAfter(_run(correct: 27, medianMs: 500)), 500);
      expect(medianAfter(_run(correct: 27, medianMs: null)), 500);
      expect(medianAfter(_run(correct: 28, medianMs: 900)), 900);
      expect(medianAfter(_run(correct: 28, medianMs: 800)), 800);
      expect(medianAfter(_run(correct: 27, medianMs: 100)), 800);
    });

    test('best countdown is an exact one, then the fastest', () {
      final store = StatsStore(MemoryKeyValueStore());
      int? bestAfter(int correct, int ms) {
        store.addDrill(
          _run(
            id: DrillId.deckCountdown,
            correct: correct,
            attempts: 1,
            elapsedMs: ms,
            medianMs: ms,
          ),
        );
        return store
            .best(DrillId.deckCountdown, 'hiLo', 1)
            ?.elapsed
            .inMilliseconds;
      }

      expect(bestAfter(0, 5000), isNull); // a wrong count is no best
      expect(bestAfter(1, 60000), 60000);
      expect(bestAfter(1, 40000), 40000);
      expect(bestAfter(0, 1000), 40000);
    });

    test('300 runs are kept; best, status and count outlive them', () async {
      final kv = MemoryKeyValueStore();
      final store = StatsStore(kv)
        ..addDrill(_run(correct: 30, qualified: true));
      for (var i = 0; i < 305; i++) {
        store.addDrill(
          _run(id: DrillId.trueCount, correct: i % 20, attempts: 20),
        );
      }
      await pumpEventQueue();
      final again = StatsStore(kv);
      await again.load();
      expect(again.history(limit: 999), hasLength(300));
      expect(again.history(), hasLength(20));
      expect(again.history(limit: 1).single.correct, 304 % 20);
      // The oldest runs of the drill with the most make room.
      expect(again.history(id: DrillId.trueCount, limit: 999), hasLength(299));
      expect(again.history(id: id), hasLength(1));
      expect(again.runs(DrillId.trueCount, 'hiLo', 1), 305);
      expect(again.best(id, 'hiLo', 1)!.correct, 30);
      expect(again.status(id, 'hiLo', 1), SkillStatus.proficient);
      again.addDrill(_run(qualified: true, at: DateTime(2026, 3, 9)));
      expect(again.status(id, 'hiLo', 1), SkillStatus.mastered);
    });
  });

  group('cells', () {
    test('weakness runs from 0 to 1 over the last five answers', () {
      final store = StatsStore(MemoryKeyValueStore());
      double w() => store.weakness('S17', 'c');
      expect(w(), 0.5);
      store.recordCell('S17', 'c', false);
      expect(w(), closeTo(0.6, 1e-9));
      for (var i = 0; i < 4; i++) {
        store.recordCell('S17', 'c', false);
      }
      expect(w(), 1);
      for (var i = 0; i < 5; i++) {
        store.recordCell('S17', 'c', true);
      }
      expect(w(), 0);
      expect(store.weakness('H17', 'c'), 0.5);
    });

    test('mostMissed lists recent misses, worst first', () {
      final store = StatsStore(MemoryKeyValueStore());
      void answers(String cell, String pattern) {
        for (final a in pattern.split('')) {
          store.recordCell('S17', cell, a == '1');
        }
      }

      answers('forgiven', '011111');
      answers('once', '01');
      answers('twice', '1010');
      answers('older', '0111101');
      expect(store.mostMissed('S17').map((r) => r.cell), [
        'twice',
        'older',
        'once',
      ]);
      expect(store.mostMissed('S17', limit: 1), hasLength(1));
      expect(store.mostMissed('H17'), isEmpty);
    });
  });

  group('table', () {
    test('rounds, bets, checks and bankroll add up and survive', () async {
      final kv = MemoryKeyValueStore();
      final store = StatsStore(kv);
      expect(store.table.bankroll, startingBankroll);
      void round(int net, BetGrade? bet) => store.addRound(
        hands: 2,
        decisions: 3,
        correct: 2,
        net: net,
        bet: bet,
      );
      round(-1000, null);
      round(-1000, BetGrade.right);
      round(-1000, BetGrade.fine);
      round(-500, BetGrade.off);
      store.addCountCheck(exact: true, close: true);
      store.addCountCheck(exact: false, close: true);
      store.addCountCheck(exact: false, close: false);
      await pumpEventQueue();

      final again = StatsStore(kv);
      await again.load();
      expect(again.table.toJson(), {
        'rounds': 4,
        'hands': 8,
        'decisions': 12,
        'correct': 8,
        'checks': 3,
        'checksExact': 1,
        'checksClose': 2,
        'bets': 3,
        'betsGood': 2,
        'bankroll': 96500,
      });
      again.resetBankroll();
      expect(again.table.bankroll, startingBankroll);
      expect(again.table.rounds, 4);
    });
  });

  test('one drill does not push the others out of the history', () {
    final store = StatsStore(MemoryKeyValueStore());
    for (final (id, variant) in [
      (DrillId.trueCount, 'hiLo'),
      (DrillId.runningCount, 'hiLo'),
      (DrillId.cardFlash, 'ko'),
    ]) {
      for (var i = 0; i < 20; i++) {
        store.addDrill(_run(id: id, variant: variant));
      }
    }
    for (var i = 0; i < 400; i++) {
      store.addDrill(_run(correct: i % 30));
    }
    final kept = store.history(limit: 999);
    expect(kept, hasLength(300));
    expect(kept.where((r) => r.id == DrillId.trueCount), hasLength(20));
    expect(kept.where((r) => r.id == DrillId.runningCount), hasLength(20));
    expect(kept.where((r) => r.variant == 'ko'), hasLength(20));
    expect(kept.first.correct, 399 % 30, reason: 'newest first');
    expect(store.runs(DrillId.cardFlash, 'hiLo', 1), 400);
    // A run without an answer is no run.
    store.addDrill(_run(attempts: 0, correct: 0, completed: false));
    expect(store.runs(DrillId.cardFlash, 'hiLo', 1), 400);
  });

  test('damaged statistics keep every usable part', () async {
    final kv = MemoryKeyValueStore({
      'ace_count.stats': _doc({
        'drills': [
          _run().toJson(),
          'x',
          {'id': 'gone'},
        ],
        'skills': {
          'cardFlash/hiLo/1': {
            'best': _run(completed: false).toJson(),
            'days': ['2026-3-1', '2026-3-1', 4],
          },
          'cardFlash/hiLo/2': 'x',
        },
        'cells': {
          'S17': {
            'a': {'right': 1, 'wrong': 2, 'recent': '100'},
            'b': {'right': -1, 'wrong': 'x', 'recent': '1002'},
            'c': 0,
          },
          'H17': [],
        },
        'table': {'rounds': 'x', 'decisions': 5, 'correct': 9, 'bankroll': -5},
      }),
    });
    final store = StatsStore(kv);
    await store.load();
    expect(store.recovered, isFalse);
    expect(store.history(), hasLength(1));
    expect(store.best(DrillId.cardFlash, 'hiLo', 1), isNull);
    expect(
      store.status(DrillId.cardFlash, 'hiLo', 1),
      SkillStatus.proficient,
      reason: 'a repeated day counts once',
    );
    expect(store.status(DrillId.cardFlash, 'hiLo', 2), SkillStatus.fresh);
    expect(store.mostMissed('S17').single.cell, 'a');
    expect(store.weakness('S17', 'b'), 0.5);
    expect(store.table.rounds, 0);
    expect(store.table.correct, 5);
    expect(store.table.bankroll, startingBankroll);
  });

  test('clear removes all statistics', () async {
    final kv = MemoryKeyValueStore();
    final store = StatsStore(kv)
      ..addDrill(_run(qualified: true))
      ..recordCell('S17', 'c', false)
      ..addRound(hands: 1, decisions: 1, correct: 1, net: -99995);
    await store.clear();
    for (final s in [store, StatsStore(kv)]) {
      await s.load();
      expect(s.history(), isEmpty);
      expect(s.best(DrillId.cardFlash, 'hiLo', 1), isNull);
      expect(s.mostMissed('S17'), isEmpty);
      expect(s.table.toJson(), const TableStats().toJson());
    }
  });

  group('a read that failed at launch', () {
    Future<(MemoryKeyValueStore, ProgressStore)> missed() async {
      final kv = MemoryKeyValueStore();
      final before = ProgressStore(kv, now: DateTime.now);
      await before.load();
      before.setStep('one', 'c');
      await before.retrySave();
      kv.failReads = true;
      final store = ProgressStore(kv, now: DateTime.now);
      await store.load();
      expect(store.unread, isTrue);
      return (kv, store);
    }

    test('is made up for by reading again', () async {
      final (kv, store) = await missed();
      await store.readAgain();
      expect(store.unread, isTrue);
      expect(store.saveFailed.value, isFalse, reason: 'nothing to save');
      kv.failReads = false;
      await store.readAgain();
      expect(store.unread, isFalse);
      expect(store.of('one').stepId, 'c');
    });

    test('does not lose a place to a lesson that was only opened', () async {
      final (kv, store) = await missed();
      kv.failReads = false;
      store.setStep('one', 'a', order: ['a', 'b', 'c'], opening: true);
      await pumpEventQueue();
      expect(store.of('one').stepId, 'c');
      store.setStep('one', 'b', order: ['a', 'b', 'c']);
      expect(store.of('one').stepId, 'b');
      expect(store.of('one').furthest, 'c');
    });
  });

  test('progress saved before the furthest step was kept still opens', () {
    final p = LessonProgress.fromJson({'step': 'b'});
    expect((p.stepId, p.furthest), ('b', 'b'));
  });
}

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:flutter_test/flutter_test.dart';

/// Diagnoses [given] for [cards]; the correct count is computed here.
Diagnosis count(
  int given,
  String cards, {
  int start = 0,
  CountingSystem system = CountingSystem.hiLo,
}) {
  final list = PlayingCard.parseAll(cards);
  return diagnoseCount(
    given: given,
    correct: list.fold(start, (sum, c) => sum + system.tag(c.rank)),
    cards: list,
    start: start,
    system: system,
  );
}

DiagnosisKind trueKind(
  int given,
  int running,
  double left, {
  double? total,
  TrueCountRounding rounding = TrueCountRounding.floor,
}) => diagnoseTrueCount(
  given: given,
  running: running,
  decksLeft: left,
  totalDecks: total,
  rounding: rounding,
).kind;

void main() {
  group('running count', () {
    test('wrong side of zero', () {
      final d = count(-3, '2s 3s 4s');
      expect(d.kind, DiagnosisKind.signFlipped);
      expect(
        d.message,
        'Right size, wrong side of zero. Low cards add, high cards subtract.',
      );
    });

    test('ace counted as a low card', () {
      final one = count(4, '2s 3s 4s As'); // correct 2
      expect(one.kind, DiagnosisKind.aceCountedLow);
      expect(
        one.message,
        'Looks like the ace was counted as low. Aces are \u22121.',
      );
      final two = count(5, '2s 3s 4s As Ah'); // correct 1
      expect(two.kind, DiagnosisKind.aceCountedLow);
      expect(two.message, contains('aces were'));
    });

    test('ace skipped', () {
      final one = count(3, '2s 3s 4s As');
      expect(one.kind, DiagnosisKind.aceSkipped);
      expect(one.message, 'Did you skip an ace? Aces are \u22121.');
      final two = count(3, '2s 3s 4s As Ah');
      expect(two.kind, DiagnosisKind.aceSkipped);
      expect(two.message, contains('the aces'));
    });

    test('ace rules need an ace tagged -1', () {
      // Correct 3 in Hi-Opt I, where the ace is 0.
      const system = CountingSystem.hiOptI;
      expect(
        count(4, '3s 4s 5s As', system: system).kind,
        DiagnosisKind.offByOne,
      );
      expect(
        count(5, '3s 4s 5s As', system: system).kind,
        DiagnosisKind.replay,
      );
      expect(
        count(4, '3s 4s As', system: CountingSystem.omegaII).kind,
        DiagnosisKind.offByOne,
      );
      expect(
        count(4, '3s 4s As', system: CountingSystem.zen).kind, // correct 2
        DiagnosisKind.aceCountedLow,
      );
    });

    test('restarted at zero', () {
      final d = count(2, '2s 3s', start: 5); // correct 7
      expect(d.kind, DiagnosisKind.restartedAtZero);
      expect(d.message, contains('+5'));
      expect(count(2, '2s 3s', start: -4).kind, DiagnosisKind.signFlipped);
      expect(
        count(2, '2s 3s', start: -20, system: CountingSystem.ko).kind,
        DiagnosisKind.restartedAtZero,
      );
    });

    test('one off, either way', () {
      expect(count(4, '2s 3s 4s').kind, DiagnosisKind.offByOne);
      expect(count(2, '2s 3s 4s').kind, DiagnosisKind.offByOne);
      expect(count(-1, '2s Ks').kind, DiagnosisKind.offByOne);
    });

    test('anything else is replayed', () {
      final d = count(9, '2s 3s 4s');
      expect(d.kind, DiagnosisKind.replay);
      expect(d.message, "Let's replay it slowly.");
    });

    test('earlier rules win', () {
      // One ace, correct 1: 2 fits both "skipped" and "one off".
      expect(count(2, '2s 3s As').kind, DiagnosisKind.aceSkipped);
      // One ace, correct -1: 1 fits both "flipped" and "ace low".
      expect(count(1, 'As').kind, DiagnosisKind.signFlipped);
    });
  });

  group('true count', () {
    test('divided by the decks played', () {
      expect(trueKind(6, 12, 4, total: 6), DiagnosisKind.dividedByPlayed);
      expect(trueKind(6, 12, 4), DiagnosisKind.other);
      // Nothing played yet: no division by zero.
      expect(trueKind(9, 12, 6, total: 6), DiagnosisKind.other);
    });

    test('not divided', () {
      final d = diagnoseTrueCount(given: 12, running: 12, decksLeft: 4);
      expect(d.kind, DiagnosisKind.notDivided);
      expect(
        d.message,
        'That is the running count. Now divide by the decks left.',
      );
    });

    test('rounded toward zero instead of down', () {
      final d = diagnoseTrueCount(given: -1, running: -4, decksLeft: 3);
      expect(d.kind, DiagnosisKind.wrongRounding);
      expect(
        d.message,
        'Close. Below zero, round down: \u22121.33 becomes \u22122.',
      );
    });

    test('rounded down when the setting truncates', () {
      final d = diagnoseTrueCount(
        given: -2,
        running: -4,
        decksLeft: 3,
        rounding: TrueCountRounding.truncate,
      );
      expect(d.kind, DiagnosisKind.wrongRounding);
      expect(d.message, contains('\u22121.33 becomes \u22121'));
    });

    test('rounded up', () {
      expect(trueKind(3, 7, 3), DiagnosisKind.roundedUp);
      expect(
        trueKind(3, 7, 3, rounding: TrueCountRounding.truncate),
        DiagnosisKind.roundedUp,
      );
    });

    test('wrong side of zero', () {
      expect(trueKind(-3, 12, 4), DiagnosisKind.signFlipped);
      expect(trueKind(2, -4, 3), DiagnosisKind.signFlipped);
    });

    test('anything else names the method for the chosen rounding', () {
      final floor = diagnoseTrueCount(given: 9, running: 12, decksLeft: 4);
      expect(floor.kind, DiagnosisKind.other);
      expect(floor.message, contains('round down'));
      final truncate = diagnoseTrueCount(
        given: 9,
        running: 12,
        decksLeft: 4,
        rounding: TrueCountRounding.truncate,
      );
      expect(truncate.message, contains('drop the fraction'));
    });

    test('earlier rules win', () {
      // 1 deck played of 5: dividing by it leaves the running count.
      expect(trueKind(12, 12, 4, total: 5), DiagnosisKind.dividedByPlayed);
    });
  });
}

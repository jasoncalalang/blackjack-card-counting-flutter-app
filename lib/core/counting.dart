import 'dart:math';

import 'package:ace_count/core/cards.dart';

enum CountingSystem {
  hiLo('Hi-Lo'),
  ko('KO'),
  hiOptI('Hi-Opt I'),
  omegaII('Omega II'),
  zen('Zen');

  const CountingSystem(this.label);
  final String label;
  int tag(Rank rank) => switch (this) {
    CountingSystem.hiLo => switch (rank.value) {
      <= 6 => 1,
      <= 9 => 0,
      _ => -1,
    },
    CountingSystem.ko => switch (rank.value) {
      <= 7 => 1,
      <= 9 => 0,
      _ => -1,
    },
    CountingSystem.hiOptI => switch (rank.value) {
      >= 3 && <= 6 => 1,
      10 => -1,
      _ => 0,
    },
    CountingSystem.omegaII => switch (rank.value) {
      2 || 3 || 7 => 1,
      4 || 5 || 6 => 2,
      9 => -1,
      10 => -2,
      _ => 0,
    },
    CountingSystem.zen => switch (rank.value) {
      2 || 3 || 7 => 1,
      4 || 5 || 6 => 2,
      10 => -2,
      11 => -1,
      _ => 0,
    },
  };
  List<int> get distinctTags =>
      {for (final r in Rank.values) tag(r)}.toList()
        ..sort(); // ascending, e.g. [-1, 0, 1]
  bool get isBalanced => this != CountingSystem.ko; // all but ko
  bool get usesTrueCount => isBalanced; // == isBalanced
  int initialRunningCount(int decks) => this == CountingSystem.ko
      ? 4 - 4 * decks
      : 0; // ko: 4 - 4 * decks, else 0
  int get fullDeckSum => this == CountingSystem.ko ? 4 : 0; // 0, ko 4
  int get level => this == CountingSystem.omegaII || this == CountingSystem.zen
      ? 2
      : 1; // 1 or 2
  double get hiLoScale => switch (this) {
    CountingSystem.hiLo || CountingSystem.ko => 1,
    CountingSystem.hiOptI => 0.9,
    CountingSystem.omegaII || CountingSystem.zen => 1.8,
  }; // hiLo 1, ko 1, hiOptI 0.9, omegaII 1.8, zen 1.8. Approximate; bet advice only.
}

enum TrueCountRounding { floor, truncate }

enum DeckEstimate { exact, half, whole }

/// Cards the estimate stands for: nearest multiple of 26 or 52, never below
/// one step. exact: the number itself, at least 1.
int estimatedCards(int cardsRemaining, DeckEstimate estimate) {
  final step = switch (estimate) {
    DeckEstimate.exact => 1,
    DeckEstimate.half => 26,
    DeckEstimate.whole => 52,
  };
  return max(step, (cardsRemaining + step ~/ 2) ~/ step * step);
}

int cardsFromDecks(double decks) => (decks * 52).round(); // 3.5 -> 182

/// Integer arithmetic only. floor: (a - a % n) ~/ n with a = running * 52.
int trueCount({
  required int running,
  required int cardsRemaining,
  TrueCountRounding rounding = TrueCountRounding.floor,
  DeckEstimate estimate = DeckEstimate.exact,
}) {
  final n = estimatedCards(cardsRemaining, estimate);
  final a = running * 52;
  return switch (rounding) {
    TrueCountRounding.floor => (a - a % n) ~/ n,
    TrueCountRounding.truncate => a ~/ n,
  };
}

/// Unrounded, for showing the working.
double trueCountExact({
  required int running,
  required int cardsRemaining,
  DeckEstimate estimate = DeckEstimate.exact,
}) => running * 52 / estimatedCards(cardsRemaining, estimate);

String signed(num v) => v == 0
    ? '0'
    : (v > 0 ? '+$v' : '\u2212${v.abs()}'); // '+3', '−4' (U+2212), '0'
String spokenSigned(num v) => v == 0
    ? 'zero'
    : (v > 0 ? 'plus $v' : 'minus ${v.abs()}'); // 'plus 3', 'minus 4', 'zero'
String formatDecks(double decks) {
  final s = decks.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
} // '4.5', '4'

class RunningCounter {
  RunningCounter({required this.system, required this.decks})
    : _running = system.initialRunningCount(decks);
  final List<int> _tags = [];
  int _running;
  final CountingSystem system;
  final int decks;
  int get running => _running;
  int get cardsSeen => _tags.length;
  int get cardsRemaining =>
      max(0, decks * 52 - cardsSeen); // decks * 52 - seen, at least 0
  void see(PlayingCard card) => addTag(system.tag(card.rank));
  void seeAll(Iterable<PlayingCard> cards) => cards.forEach(see);
  void addTag(int tag) {
    _tags.add(tag);
    _running += tag;
  } // manual entry; counts one card

  bool undo() {
    if (_tags.isEmpty) return false;
    _running -= _tags.removeLast();
    return true;
  } // false when there is nothing to undo

  void reset() {
    _tags.clear();
    _running = system.initialRunningCount(decks);
  } // to initialRunningCount
}

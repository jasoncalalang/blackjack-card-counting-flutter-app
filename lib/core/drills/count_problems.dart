import 'dart:math';

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/shoe.dart';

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
  int answer(TrueCountRounding rounding, {double? estimate}) => trueCount(
    running: running,
    cardsRemaining: cardsFromDecks(estimate ?? decksLeft),
    rounding: rounding,
  ); // estimate: learner's decks left
}

class CountProblemGenerator {
  CountProblemGenerator(
    this._random, {
    required this.system,
    required this.decks,
  }) : _shoe = Shoe(decks: decks, penetration: 1, random: _random);

  static const minRunning = -12, maxRunning = 18;
  static const minTrueCount = -6, maxTrueCount = 8;

  /// Fewer decks than this leave nothing to estimate, so true count problems
  /// use a six-deck shoe instead.
  static const minTrueCountDecks = 4;

  final Random _random;
  final CountingSystem system;
  final int decks;

  final Map<Rank, int> _missed = {}; // right answers still needed
  PlayingCard? _lastFlash;

  Shoe _shoe;
  int? _carried; // the count so far, null before the first carried round
  bool _newShoe = true;

  TrueCountProblem? _lastTrueCount;

  /// Whether the last [running] problem began with a fresh shuffle.
  bool get startedNewShoe => _newShoe;

  FlashProblem flash(DrillLevel level) {
    final cards = <PlayingCard>[];
    while (cards.length < level.perFlash) {
      final rank = _pickRank(byFrequency: level.number >= 3);
      var card = PlayingCard(rank, Suit.values[_random.nextInt(4)]);
      // The same card twice would look like nothing happened.
      while (cards.contains(card) || (cards.isEmpty && card == _lastFlash)) {
        card = PlayingCard(rank, Suit.values[(card.suit.index + 1) % 4]);
      }
      cards.add(card);
    }
    _lastFlash = cards.first;
    return FlashProblem(cards, _sum(cards));
  }

  /// Ten, jack, queen and king share one value, so an even spread over values
  /// gives each of them a quarter of the weight.
  Rank _pickRank({required bool byFrequency}) {
    int weight(Rank r) =>
        (byFrequency || !r.isTen ? 4 : 1) * (_missed.containsKey(r) ? 3 : 1);
    final total = Rank.values.fold(0, (sum, r) => sum + weight(r));
    var pick = _random.nextInt(total);
    for (final r in Rank.values) {
      pick -= weight(r);
      if (pick < 0) return r;
    }
    return Rank.values.last;
  }

  void recordFlash(Rank rank, bool ok) {
    if (!ok) {
      _missed[rank] = 2;
    } else if (_missed[rank] case final left?) {
      left > 1 ? _missed[rank] = left - 1 : _missed.remove(rank);
    }
  } // missed ranks draw 3x until right twice

  RunningCountProblem running(DrillLevel level) {
    final count = level.cardsPerItem;
    final carried = level.number >= 4 ? _carried : null;
    _newShoe = carried == null || _shoe.cardsRemaining < count;
    if (_newShoe) _shoe = Shoe(decks: decks, penetration: 1, random: _random);
    final start = _newShoe ? system.initialRunningCount(decks) : carried!;
    final cards = [for (var i = 0; i < count; i++) _shoe.draw()];
    _separateTwins(cards, level.perFlash);
    final answer = start + _sum(cards);
    _carried = answer;
    return RunningCountProblem(
      groups: [
        for (var i = 0; i < count; i += level.perFlash)
          cards.sublist(i, min(i + level.perFlash, count)),
      ],
      start: start,
      answer: answer,
    );
  } // from level 4 the shoe and count carry over

  /// Two identical flashes in a row look like one. Reorders the round so that
  /// does not happen; the cards, and so the count, stay the same.
  void _separateTwins(List<PlayingCard> cards, int per) {
    int? twin() {
      for (var i = per; i + per <= cards.length; i += per) {
        var same = true;
        for (var k = 0; k < per; k++) {
          same = same && cards[i + k] == cards[i + k - per];
        }
        if (same) return i;
      }
      return null;
    }

    for (var tries = 0; tries < 100; tries++) {
      final i = twin();
      if (i == null) return;
      final j = _random.nextInt(cards.length);
      final card = cards[i];
      cards[i] = cards[j];
      cards[j] = card;
    }
  }

  CountdownProblem countdown() {
    final shoe = Shoe(decks: 1, penetration: 1, random: _random);
    final hidden = shoe.draw();
    final shown = [for (var i = 0; i < 51; i++) shoe.draw()];
    final start = system.initialRunningCount(1);
    return CountdownProblem(
      shown: shown,
      hidden: hidden,
      start: start,
      answer: start + _sum(shown),
    );
  } // one deck; start = initialRunningCount(1)

  TrueCountProblem trueCount(DrillLevel level) {
    final total = decks < minTrueCountDecks ? 6 : decks;
    final halves = switch (level.number) {
      <= 3 => [for (var d = 1; d <= min(6, total - 1); d++) d * 2],
      4 => [for (var h = 1; h < min(12, total * 2); h += 2) h],
      _ => [for (var h = 1; h < min(12, total * 2); h++) h],
    };
    // One deck left divides evenly, so level 2 starts at two.
    if (level.number == 2) halves.remove(2);
    final negative = level.number >= 3 && _random.nextBool();
    while (true) {
      final half = halves[_random.nextInt(halves.length)];
      final options = [
        for (var r = minRunning; r <= maxRunning; r++)
          if (r != 0 && r.isNegative == negative && _fits(r, half, level)) r,
      ];
      if (options.isEmpty) continue;
      final problem = TrueCountProblem(
        running: options[_random.nextInt(options.length)],
        decksLeft: half / 2,
        totalDecks: total,
      );
      final last = _lastTrueCount;
      if (options.length > 1 &&
          problem.running == last?.running &&
          problem.decksLeft == last?.decksLeft) {
        continue;
      }
      return _lastTrueCount = problem;
    }
  }

  bool _fits(int running, int halfDecks, DrillLevel level) {
    final exact = running * 2 % halfDecks == 0;
    if (level.number == 1 && !exact || level.number == 2 && exact) return false;
    final tc = (running * 2 / halfDecks).floor();
    return tc >= minTrueCount && tc <= maxTrueCount;
  }

  int _sum(List<PlayingCard> cards) =>
      cards.fold(0, (sum, c) => sum + system.tag(c.rank));
}

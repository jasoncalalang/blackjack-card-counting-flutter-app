import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/diagnosis.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/engine/round_engine.dart';
import 'package:ace_count/core/engine/round_events.dart';
import 'package:ace_count/core/hand.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/shoe.dart';
import 'package:ace_count/core/strategy/advisor.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/features/table/table_text.dart';
import 'package:ace_count/state/stores.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:flutter/foundation.dart';

typedef ShoeFactory = Shoe Function(GameRules rules, Random random);

Shoe _newShoe(GameRules rules, Random random) =>
    Shoe(decks: rules.decks, penetration: rules.penetration, random: random);

/// A player hand as far as it has been shown.
class TableHand {
  TableHand({
    required this.bet,
    this.fromSplit = false,
    List<PlayingCard>? cards,
  }) : cards = cards ?? [];
  final List<PlayingCard> cards;
  final bool fromSplit;
  Cents bet;
  HandOutcome? outcome;
  Cents? net;
  BlackjackHand get hand => BlackjackHand(List.of(cards), fromSplit: fromSplit);
}

/// Something the coach says.
class TableNote {
  const TableNote({
    required this.good,
    required this.title,
    required this.message,
    this.hint = false,
  });

  /// [hint]: asked for, so it comes on its own. Other notes are part of what is
  /// spoken about the play they follow.
  final bool good, hint;
  final String title, message;
}

/// What happened since the last shuffle.
class ShoeLog {
  ShoeLog(this.system);

  /// The system this shoe was counted with. The next shoe may use another.
  final CountingSystem system;
  int rounds = 0;
  int decisions = 0, correct = 0, missedDeviations = 0, hints = 0;
  int checks = 0, checksExact = 0, checksClose = 0;
  int bets = 0, betsGood = 0;
  int peeks = 0;
  Cents net = 0;

  /// One line for each play that differed from the advice.
  final List<String> slips = [];

  /// Chart cells missed with basic strategy.
  final Set<String> cells = {};

  static const _targets = (plays: 0.97, checks: 0.9, bets: 0.9);

  /// The drill for the part furthest below its target, or null when every
  /// part is on target.
  DrillId? get weakest {
    double gap(int good, int all, double target) =>
        all == 0 ? 0 : target - good / all;
    final plays = gap(correct, decisions, _targets.plays);
    final count = gap(checksExact, checks, _targets.checks);
    final sizing = gap(betsGood, bets, _targets.bets);
    final worst = [plays, count, sizing].reduce(max);
    if (worst <= 0) return null;
    if (worst == count) return DrillId.runningCount;
    if (worst == plays) {
      if (missedDeviations * 2 <= decisions - correct) {
        return DrillId.basicStrategy;
      }
      // The index drill is for Hi-Lo. In another system these were insurance
      // bets, which are read off the count.
      if (system == CountingSystem.hiLo) return DrillId.deviations;
    }
    return system.usesTrueCount ? DrillId.trueCount : DrillId.runningCount;
  }
}

/// One answer in a count check.
class CountAnswer {
  const CountAnswer({required this.given, required this.correct, this.hint});
  final int given, correct;
  final String? hint;
  bool get exact => given == correct;
  bool get within1 => (given - correct).abs() <= 1;
}

/// Runs the practice table: replays what [RoundEngine] did one card at a time,
/// keeps the count of the cards shown so far, and grades bets, plays and count
/// checks. It holds no blackjack rules of its own.
class TableController extends ChangeNotifier {
  TableController({
    required AppSettings settings,
    required this._options,
    required this._stats,
    required this._random,
    this._createShoe = _newShoe,
  }) : _settings = settings,
       _rules = settings.rules,
       _system = settings.system,
       _chipResets = _stats.chipResets,
       _clears = _stats.clears {
    _startShoe(_stats.table.bankroll);
    _stats.addListener(_statsChanged);
  }

  final StatsStore _stats;
  final Random _random;
  final ShoeFactory _createShoe;

  AppSettings _settings;
  TableOptions _options;
  GameRules _rules;
  CountingSystem _system;
  late StrategyAdvisor _advisor;
  late RoundEngine _engine;
  late RunningCounter _counter;
  List<PlayingCard> _seen = [];
  int _remaining = 0;

  final Queue<RoundEvent> _queue = Queue();
  List<RoundEvent> _batch = const [];
  Timer? _timer;
  bool _paused = false, _disposed = false;

  List<TableHand> _hands = [];
  List<PlayingCard> _dealer = [];
  bool _holeHidden = false;
  int _active = 0;
  Cents _bankroll = 0;
  Cents _roundNet = 0;
  Cents _before = 0; // the chips before this round's bet
  ({bool taken, Cents net})? _insurance;

  int _chipResets, _clears; // the resets seen so far
  bool _freshChips = false; // waiting for the hand in play to end

  int _betUnits = 1;
  bool _shuffled = false, _peeking = false, _checking = false;
  bool _hinted = false;
  int _sinceCheck = 0;
  int _decisions = 0, _correct = 0;
  final List<String> _roundSlips = [];
  TableNote? _note;
  bool? _lastPlayRight;
  int? _gradedHand;
  late ShoeLog _log;
  ShoeLog? _lastShoe;

  /// Show every card at once, for screen readers.
  bool instant = false;

  /// The newest sentence for screen readers. [spokenId] changes with it.
  String spoken = '';

  /// [spoken] with what the coach says about it. One message, because a second
  /// one could cut off the first.
  String announcement = '';
  int spokenId = 0;

  // What is on the table.

  GameRules get rules => _rules;
  CountingSystem get system => _system;
  TableOptions get options => _options;
  RoundPhase get phase => _engine.phase;
  bool get busy => _queue.isNotEmpty;
  List<TableHand> get hands => UnmodifiableListView(_hands);
  List<PlayingCard> get dealer => UnmodifiableListView(_dealer);
  bool get holeHidden => _holeHidden;
  int get activeHand => _active;
  Cents get bankroll => _bankroll;

  /// The bet of the current round is on the table and not settled.
  bool get midHand =>
      phase == RoundPhase.playerTurn || phase == RoundPhase.insurance;
  bool get betweenHands => !busy && !midHand;

  /// The round has ended and its result is showing.
  bool get showsResult => !busy && phase == RoundPhase.settled;
  Set<PlayerAction> get legalActions => busy ? const {} : _engine.legalActions;
  bool get canInsure => !busy && _engine.canInsure;
  Cents get insuranceStake => _hands.isEmpty ? 0 : _hands.first.bet ~/ 2;
  ({bool taken, Cents net})? get insurance => _insurance;
  Cents get roundNet => _roundNet;

  // The count.

  int get running => _counter.running;
  int get startingCount => _system.initialRunningCount(_rules.decks);
  int get cardsRemaining => _remaining;

  /// The estimate the true count divides by.
  double get decksLeft => estimatedCards(_remaining, _settings.estimate) / 52;
  int? get trueCountNow => _system.usesTrueCount
      ? trueCount(
          running: running,
          cardsRemaining: _remaining,
          rounding: _settings.rounding,
          estimate: _settings.estimate,
        )
      : null;

  /// The count for index plays, which are defined for rounding down whatever
  /// the learner's own rounding is.
  int? get playCount => _system.usesTrueCount
      ? trueCount(
          running: running,
          cardsRemaining: _remaining,
          estimate: _settings.estimate,
        )
      : null;

  /// 'The true count is −2', and how it was rounded when the count on screen
  /// says something else.
  String get _playCountText =>
      'The true count is ${signed(playCount!)}'
      '${playCount == trueCountNow ? '' : ', rounded down as index plays need'}.';
  bool get peeking => _peeking;
  bool get checking => _checking;
  bool get countVisible =>
      !_checking &&
      (_options.countDisplay == CountDisplay.always ||
          (_options.countDisplay == CountDisplay.peek && _peeking));

  // Bets.

  int get betUnits => _betUnits;
  Cents get bet => _betUnits * unitCents;
  int get maxUnits => min(maxBetUnits, _engine.bankroll ~/ unitCents);
  bool get broke => betweenHands && maxUnits < 1;
  bool get canDeal =>
      !busy && phase == RoundPhase.betting && _betUnits <= maxUnits;

  /// For the count now, limited to what the chips allow.
  BetAdvice get betAdvice => adviseBet(
    system: _system,
    rules: _rules,
    trueCount: trueCountNow,
    running: running,
    maxUnits: min(betRamp.last, max(1, maxUnits)),
  );

  /// Shown before the bet. Null when advice is off or a shuffle comes first.
  BetAdvice? get suggestedBet =>
      _options.betAdvice != BetAdviceMode.before ||
          !betweenHands ||
          broke ||
          (phase == RoundPhase.settled && shuffleNext)
      ? null
      : betAdvice;

  /// Bets are only judged when the learner is working on the count.
  bool get gradesBets =>
      _options.betAdvice != BetAdviceMode.off ||
      _options.checkEvery > 0 ||
      _options.coachDeviations;

  // Shoe and coach.

  /// The cut card is out, so the next round starts with a shuffle.
  bool get shuffleNext => _engine.shoe.cutCardReached;

  /// The shoe was just shuffled and no card has been dealt.
  bool get justShuffled => _shuffled;
  bool get newRulesWaiting =>
      _settings.rules != _rules || _settings.system != _system;
  ShoeLog get log => _log;

  /// The shoe that ended with the last shuffle.
  ShoeLog? get lastShoe => _lastShoe;
  TableNote? get note => _note;

  /// Set after a graded play when the coach answers right away.
  bool? get lastPlayRight => _lastPlayRight;

  /// The hand whose last play was right, which may not be the active one.
  int? get tickedHand => _lastPlayRight == true ? _gradedHand : null;

  /// Index plays are for Hi-Lo only.
  bool get deviationsApply =>
      _options.coachDeviations && _system == CountingSystem.hiLo;
  bool get canHint => !busy && midHand && _options.coach != CoachMode.off;
  bool get checkDue =>
      _options.checkEvery > 0 &&
      showsResult &&
      _sinceCheck >= _options.checkEvery;

  // Settings.

  void setOptions(TableOptions options) {
    _options = options;
    if (options.countDisplay != CountDisplay.peek) _peeking = false;
    notifyListeners();
  }

  /// New rules or another system wait for the next shoe, unless this one has
  /// not been used yet.
  void applySettings(AppSettings settings) {
    _settings = settings;
    if (newRulesWaiting &&
        phase == RoundPhase.betting &&
        _engine.shoe.cardsDealt == 0) {
      _startShoe(_engine.bankroll);
    }
    notifyListeners();
  }

  /// Chips and statistics can be reset in Settings while the table is open.
  void _statsChanged() {
    if (_clears != _stats.clears) {
      _clears = _stats.clears;
      _log = ShoeLog(_system);
      _lastShoe = null;
    }
    final reset = _chipResets != _stats.chipResets;
    _chipResets = _stats.chipResets;
    if (midHand) {
      if (!reset) return;
      _freshChips = true;
      return notifyListeners();
    }
    // The balance also changes when saved chips are only read after launch.
    if (!reset && _engine.bankroll == _stats.table.bankroll) return;
    _takeFreshChips();
    if (!busy) _bankroll = _engine.bankroll;
    notifyListeners();
  }

  void _takeFreshChips() {
    _freshChips = false;
    _engine.replaceBankroll(_stats.table.bankroll);
  }

  /// Ends this shoe early. Only between hands.
  void newShoe() {
    if (!betweenHands) return;
    _endShoe();
    _startShoe(_engine.bankroll);
    _shuffled = true;
    notifyListeners();
  }

  void _startShoe(Cents bankroll) {
    _rules = _settings.rules;
    _system = _settings.system;
    _log = ShoeLog(_system);
    _advisor = StrategyAdvisor(_rules);
    _counter = RunningCounter(system: _system, decks: _rules.decks);
    _seen = [];
    _engine = RoundEngine(
      rules: _rules,
      shoe: _createShoe(_rules, _random),
      bankroll: bankroll,
    );
    _remaining = _engine.shoe.cardsRemaining;
    _bankroll = bankroll;
    _clearTable();
  }

  void _endShoe() {
    _lastShoe = _log;
    _log = ShoeLog(_system);
    _sinceCheck = 0;
  }

  void _clearTable() {
    _hands = [];
    _dealer = [];
    _holeHidden = false;
    _active = 0;
    _roundNet = 0;
    _insurance = null;
    _note = null;
    _lastPlayRight = null;
    _peeking = false;
    _hinted = false;
    _betUnits = _betUnits.clamp(1, max(1, maxUnits));
  }

  // The round.

  void setBetUnits(int units) {
    _betUnits = units.clamp(1, max(1, maxUnits));
    notifyListeners();
  }

  /// Bets are graded on the count before the deal.
  void deal() {
    if (!canDeal) return;
    _clearTable();
    _shuffled = false;
    _decisions = 0;
    _correct = 0;
    _roundSlips.clear();
    BetGrade? grade;
    if (gradesBets) {
      final advice = betAdvice;
      grade = gradeBet(units: _betUnits, advice: advice);
      _log.bets++;
      if (grade != BetGrade.off) _log.betsGood++;
      if (_options.betAdvice == BetAdviceMode.after) {
        _note = _betNote(grade, advice);
      }
    }
    _betGrade = grade;
    _hands = [TableHand(bet: bet)];
    _bankroll -= bet;
    _before = _engine.bankroll;
    _run(_engine.placeBet(bet));
  }

  BetGrade? _betGrade;

  TableNote _betNote(BetGrade grade, BetAdvice advice) {
    final words =
        'The count suggested ${plural(advice.units, 'unit')} and you bet '
        '$_betUnits.';
    return switch (grade) {
      BetGrade.right => const TableNote(
        good: true,
        title: 'Good bet',
        message: 'It fits the count.',
      ),
      BetGrade.fine => TableNote(
        good: true,
        title: 'Close enough',
        message: words,
      ),
      BetGrade.off => TableNote(
        good: false,
        title: 'Bet size',
        message: [words, ?advice.caution].join(' '),
      ),
    };
  }

  void act(PlayerAction action) {
    if (!legalActions.contains(action)) return;
    final shown = _hands[_active];
    final hand = shown.hand, up = _dealer.first.rank;
    final legal = _engine.legalActions;
    final advice = _advice(hand, up, legal);
    final grade = _advisor.grade(advice, action, deviations: deviationsApply);
    final right = grade == PlayGrade.correct;
    final cell = cellKey(hand.key, up.value, legal);
    final where = describeCellKey(cell);
    if (!right) {
      final missed = grade == PlayGrade.missedDeviation;
      final byCount = deviationsApply && advice.deviation != null;
      if (!_hinted) {
        if (missed) {
          _log.missedDeviations++;
        } else if (hand.cards.length == 2) {
          _log.cells.add(cell);
        }
      }
      final count = byCount ? 'at true ${signed(playCount!)}, ' : '';
      _judge(
        right: false,
        slip:
            '$where: $count${advice.action.label.toLowerCase()}, '
            'not ${action.label.toLowerCase()}',
        title: byCount
            ? (missed ? 'Missed deviation' : 'Not quite')
            : 'Basic strategy says ${advice.action.label.toLowerCase()}',
        message: deviationsApply && advice.index != null
            ? '$_playCountText ${advice.reason}'
            : '$where. ${advice.reason}',
      );
    } else {
      _judge(right: true);
    }
    _run(_engine.act(action));
  }

  /// What the coach would say about this hand. Without deviations it is plain
  /// basic strategy.
  PlayAdvice _advice(BlackjackHand hand, Rank up, Set<PlayerAction> legal) {
    final counted = _countedAdvice(hand, up, legal);
    if (deviationsApply) return counted;
    final basic = _advisor.advise(hand: hand, dealerUp: up, legal: legal);
    // The count play is right too, even while the coach only teaches basics.
    return PlayAdvice(
      action: basic.action,
      basic: basic.basic,
      alsoFine: {...counted.alsoFine, counted.action},
      reason: basic.reason,
    );
  }

  /// The play for the count now. Index plays are for Hi-Lo only.
  PlayAdvice _countedAdvice(
    BlackjackHand hand,
    Rank up,
    Set<PlayerAction> legal,
  ) => _advisor.advise(
    hand: hand,
    dealerUp: up,
    legal: legal,
    trueCount: _system == CountingSystem.hiLo ? playCount : null,
  );

  void resolveInsurance({required bool take}) {
    if (busy || phase != RoundPhase.insurance || (take && !canInsure)) return;
    final worthIt = _insuranceWorthIt;
    // Without index plays, always declining is right as well.
    final right = take == worthIt || (!take && !_options.coachDeviations);
    if (!canInsure) {
      // Too few chips to insure leaves nothing to decide, so nothing to score.
      _note = null;
      _lastPlayRight = null;
      _hinted = false;
    } else if (right) {
      _judge(right: true);
    } else {
      if (!_hinted && worthIt) _log.missedDeviations++;
      _judge(
        right: false,
        slip: take ? 'Insurance: decline' : 'Insurance: take it',
        title: take ? 'Decline insurance here' : 'Insurance was worth it',
        message: _insuranceReason,
      );
    }
    _run(_engine.resolveInsurance(take: take));
  }

  bool get _insuranceWorthIt => _advisor.takeInsurance(
    system: _system,
    trueCount: playCount,
    running: running,
  );

  /// 'true +3 or higher', for the system in use.
  String get insuranceThreshold =>
      '${_system.usesTrueCount ? 'true' : 'running'} '
      '${signed(insuranceIndexFor(_system))} or higher';

  String get _insuranceReason {
    if (!gradesBets) return 'Basic strategy never takes insurance.';
    final now = _system.usesTrueCount
        ? 'true ${signed(playCount!)}'
        : 'running ${signed(running)}';
    return 'It is worth taking at $insuranceThreshold. The count is $now.';
  }

  void _judge({
    required bool right,
    String? slip,
    String? title,
    String? message,
  }) {
    _note = null;
    _lastPlayRight = null;
    if (_hinted) {
      // The learner was told the play, so it proves nothing.
      _hinted = false;
      return;
    }
    _decisions++;
    _log.decisions++;
    if (right) {
      _correct++;
      _log.correct++;
    } else {
      _log.slips.add(slip!);
      _roundSlips.add('$slip.');
    }
    if (_options.coach != CoachMode.rightAway) return;
    _lastPlayRight = right;
    _gradedHand = _active;
    if (!right) {
      _note = TableNote(good: false, title: title!, message: message!);
    }
  }

  /// Shows the play before it is made. A hinted play is not scored. A coach
  /// who only teaches basic strategy still names the play for the count when it
  /// is another one, since both are right.
  void hint() {
    if (!canHint) return;
    if (!_hinted) _log.hints++;
    _hinted = true;
    if (phase == RoundPhase.insurance) {
      final counts = _options.coachDeviations;
      final worthIt = gradesBets && _insuranceWorthIt;
      final take = worthIt && canInsure;
      _note = TableNote(
        good: true,
        hint: true,
        title: !take
            ? 'Hint: no insurance'
            : counts
            ? 'Hint: insure'
            : 'Hint: insure, by the count',
        message: counts
            ? '$_insuranceReason'
                  '${worthIt && !take ? ' You do not have the chips for it now.' : ''}'
            : take
            ? 'Basic strategy never takes insurance, but with the count it is '
                  'worth taking at $insuranceThreshold.'
            : 'Basic strategy never takes insurance.',
      );
    } else {
      final hand = _hands[_active].hand, up = _dealer.first.rank;
      final legal = _engine.legalActions;
      final advice = _advice(hand, up, legal);
      final counted = gradesBets ? _countedAdvice(hand, up, legal) : advice;
      final play = advice.action.label.toLowerCase();
      final byCount = counted.action.label.toLowerCase();
      _note = play == byCount
          ? TableNote(
              good: true,
              hint: true,
              title: 'Hint: $play',
              message: advice.reason,
            )
          : TableNote(
              good: true,
              hint: true,
              title: 'Hint: $byCount, by the count',
              message: '${counted.reason} Basic strategy alone says $play.',
            );
    }
    notifyListeners();
  }

  void dismissNote() {
    _note = null;
    notifyListeners();
  }

  void setPeeking(bool on) {
    if (_options.countDisplay != CountDisplay.peek || on == _peeking) return;
    _peeking = on;
    if (on) _log.peeks++;
    notifyListeners();
  }

  /// Clears the table for the next bet. True when the shoe was shuffled; its
  /// log is then in [lastShoe].
  bool nextRound() {
    if (!showsResult) return false;
    final shuffled = _engine.prepareNextRound().isNotEmpty;
    if (shuffled) {
      _endShoe();
      if (newRulesWaiting) {
        _startShoe(_engine.bankroll);
      } else {
        _counter.reset();
        _seen = [];
        _remaining = _engine.shoe.cardsRemaining;
      }
      _shuffled = true;
      _say(
        'Shuffling. The count starts again at ${spokenSigned(startingCount)}.',
      );
    }
    final wanted = _betUnits;
    _clearTable();
    _betFits = wanted == _betUnits;
    notifyListeners();
    return shuffled;
  }

  bool _betFits = true;

  /// False when the last bet had to be lowered to what the chips allow.
  bool get betFits => _betFits;

  /// Fresh practice chips; the shoe and the count carry on.
  void resetChips() {
    if (busy || phase != RoundPhase.betting) return;
    _stats.resetBankroll(); // comes back through _statsChanged
    _betUnits = 1;
    notifyListeners();
  }

  // Count checks.

  void beginCheck() {
    _checking = true;
    _peeking = false;
    notifyListeners();
  }

  CountAnswer checkRunning(int given) {
    String? hint;
    if (given != running) {
      final d = diagnoseCount(
        given: given,
        correct: running,
        cards: _seen,
        start: startingCount,
        system: _system,
      );
      if (d.kind != DiagnosisKind.replay) hint = d.message;
    }
    return CountAnswer(given: given, correct: running, hint: hint);
  }

  CountAnswer checkTrue(int given) {
    final correct = trueCountNow!;
    return CountAnswer(
      given: given,
      correct: correct,
      hint: given == correct
          ? null
          : diagnoseTrueCount(
              given: given,
              running: running,
              decksLeft: decksLeft,
              totalDecks: _rules.decks.toDouble(),
              rounding: _settings.rounding,
            ).message,
    );
  }

  /// Counts as one check: exact when every answer was exact, close when none
  /// was more than 1 off. Without answers the check was skipped.
  void endCheck(List<CountAnswer> answers) {
    _checking = false;
    _sinceCheck = 0;
    if (answers.isNotEmpty) {
      final exact = answers.every((a) => a.exact);
      final close = !exact && answers.every((a) => a.within1);
      _log.checks++;
      if (exact) _log.checksExact++;
      if (close) _log.checksClose++;
      _stats.addCountCheck(exact: exact, close: close);
    }
    notifyListeners();
  }

  // Replay.

  void _run(List<RoundEvent> events) {
    if (_engine.phase == RoundPhase.settled) _saveRound();
    _batch = events;
    _queue.addAll(events);
    if (instant) {
      finishReplay();
    } else {
      _step();
    }
  }

  /// Saved as soon as the engine has settled, so leaving early loses nothing.
  void _saveRound() {
    _log.rounds++;
    _sinceCheck++;
    final net = _engine.hands.fold(0, (sum, h) => sum + (h.net ?? 0));
    _log.net += net;
    final change = _freshChips ? 0 : _engine.bankroll - _before;
    if (_freshChips) _takeFreshChips();
    _stats.addRound(
      hands: _engine.hands.length,
      decisions: _decisions,
      correct: _correct,
      net: change,
      bet: _betGrade,
    );
  }

  /// Shows events up to and including the next card, then waits.
  void _step() {
    _timer = null;
    while (_queue.isNotEmpty) {
      final event = _queue.removeFirst();
      _show(event);
      if (_queue.isNotEmpty && _pauses(event)) {
        _wait();
        notifyListeners();
        return;
      }
    }
    _finished();
    notifyListeners();
  }

  static bool _pauses(RoundEvent event) =>
      event is CardDealt || event is HoleCardRevealed;

  void _wait() {
    if (_paused) return;
    _timer = Timer(
      (Motion.deal + Motion.stagger) * (1 / _options.dealSpeed),
      _step,
    );
  }

  /// Shows everything that is still to come at once.
  void finishReplay() {
    if (!busy) return;
    _timer?.cancel();
    _timer = null;
    while (_queue.isNotEmpty) {
      _show(_queue.removeFirst());
    }
    _finished();
    notifyListeners();
  }

  /// Stops dealing while the table is out of sight, and ends a peek.
  void setPaused(bool paused) {
    if (_paused == paused) return;
    _paused = paused;
    _timer?.cancel();
    _timer = null;
    if (paused) setPeeking(false);
    if (!paused && busy) _wait();
  }

  void _see(PlayingCard card) {
    _counter.see(card);
    _seen.add(card);
  }

  void _show(RoundEvent event) {
    switch (event) {
      case ShoeShuffled(:final inPlay):
        _counter.reset();
        _seen = [];
        inPlay.forEach(_see);
        final onTable = _hands.fold(
          _dealer.length,
          (n, h) => n + h.cards.length,
        );
        _remaining = _rules.decks * 52 - onTable;
      case CardDealt(:final card, :final toDealer, :final faceUp):
        _remaining--;
        if (toDealer) {
          _dealer.add(card);
          _holeHidden = !faceUp;
        } else {
          _hands[event.handIndex].cards.add(card);
        }
        if (faceUp) _see(card);
      case HoleCardRevealed(:final card):
        _holeHidden = false;
        _see(card);
      case HandActivated(:final handIndex):
        _active = handIndex;
      case ActionTaken(:final handIndex, action: PlayerAction.doubleDown):
        final hand = _hands[handIndex];
        _bankroll -= hand.bet;
        hand.bet *= 2;
      case ActionTaken(:final handIndex, action: PlayerAction.split):
        final hand = _hands[handIndex];
        _bankroll -= hand.bet;
        _hands.replaceRange(handIndex, handIndex + 1, [
          for (final card in hand.cards)
            TableHand(bet: hand.bet, fromSplit: true, cards: [card]),
        ]);
      case InsuranceResolved(:final taken, :final net):
        _insurance = (taken: taken, net: net);
        _bankroll += net;
        _log.net += net;
      case HandSettled(:final handIndex, :final outcome, :final net):
        final hand = _hands[handIndex];
        hand.outcome = outcome;
        hand.net = net;
        _bankroll += hand.bet + net;
      case RoundEnded(:final net):
        _roundNet = net;
      case ActionTaken() || InsuranceOffered() || DealerPeeked():
        break;
    }
  }

  void _finished() {
    _bankroll = _engine.bankroll;
    if (phase == RoundPhase.settled &&
        _options.coach == CoachMode.afterHand &&
        _roundSlips.isNotEmpty) {
      _note = TableNote(
        good: false,
        title: '${plural(_roundSlips.length, 'play')} to look at',
        message: _roundSlips.join('\n'),
      );
    }
    _describe();
  }

  // Words for screen readers and the result.

  bool get _singlePush =>
      _hands.length == 1 && _hands.first.outcome == HandOutcome.push;
  String get resultHeading => resultTitle(_roundNet, singlePush: _singlePush);

  /// Why the round ended as it did, then insurance if it was taken.
  String get resultDetail {
    final dealer = BlackjackHand(_dealer);
    return [
      if (_hands.length == 1)
        outcomeReason(_hands.first.outcome!, _hands.first.hand, dealer, _rules)
      else
        dealer.isBust
            ? 'The dealer busts with ${dealer.total}.'
            : 'The dealer has ${dealer.total}.',
      if (_insurance case (taken: true, :final net))
        net > 0
            ? 'Insurance won ${formatChips(net)}.'
            : 'Insurance lost ${formatChips(-net)}.',
    ].join(' ');
  }

  void _describe() {
    final several = _hands.length > 1;
    final words = <String>[];
    if (_batch.any((e) => e is CardDealt && e.toDealer && !e.faceUp)) {
      final hand = _hands.first.hand;
      words
        ..add(
          'You have ${hand.cards.map((c) => c.spoken).join(' and ')}, '
          '${spokenTotal(hand)}.',
        )
        ..add('Dealer shows ${_dealer.first.spoken}.');
      if (phase == RoundPhase.insurance) words.add('Insurance?');
    } else {
      final drawn = _batch.whereType<CardDealt>().where((e) => !e.toDealer);
      for (final e in drawn) {
        words.add(
          '${several ? 'Hand ${e.handIndex + 1}: you' : 'You'} drew '
          '${e.card.spoken}. ${_capital(spokenTotal(_hands[e.handIndex].hand))}.',
        );
      }
      if (_insurance != null && phase == RoundPhase.playerTurn) {
        if (drawn.isEmpty) words.add('The dealer does not have blackjack.');
      }
    }
    if (phase == RoundPhase.settled) {
      words
        ..add('Dealer has ${spokenTotal(BlackjackHand(_dealer))}.')
        ..add('$resultHeading.');
    } else if (several) {
      words.add('Playing hand ${_active + 1}.');
    }
    _say(words.join(' '));
    if (_note case TableNote(:final title, :final message, hint: false)) {
      announcement = spokenText('$spoken $title. $message');
    }
  }

  static String _capital(String s) => s[0].toUpperCase() + s.substring(1);

  void _say(String sentence) {
    spoken = announcement = sentence;
    spokenId++;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _stats.removeListener(_statsChanged);
    super.dispose();
  }
}

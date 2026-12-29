import 'dart:async';

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// What a drill run needs. DrillScreen builds it after setup.
class DrillRun {
  const DrillRun({
    required this.id,
    required this.level,
    required this.system,
    required this.variant,
    this.focus = const [],
  });
  final DrillId id;
  final DrillLevel level;
  final CountingSystem system;
  final String variant;
  final List<String> focus;

  /// No timed steps: the learner moves on with a button. Set by [drillVariant]
  /// when a screen reader is on.
  bool get selfPaced => variant.endsWith('-self');
}

/// One mistake line on the results screen.
class DrillMistake {
  const DrillMistake(this.question, this.answer, this.given);
  final String question, answer, given;
}

/// Frame for a running drill: X with the leave question, '12 of 20', streak
/// from 3 up, stimulus and answers. Closing with no answers yet leaves at once.
class DrillFrame extends StatelessWidget {
  const DrillFrame({
    super.key,
    required this.run,
    required this.session,
    required this.stimulus,
    required this.answers,
    this.feedback,
    this.trailing,
    this.progressText,
    required this.onLeave,
  });
  final DrillRun run;
  final DrillSession session;
  final Widget stimulus, answers;
  final Widget? feedback, trailing;
  final String? progressText; // replaces '12 of 20'
  final VoidCallback onLeave; // caller finishes the session as not completed

  Future<void> _close(BuildContext context) async {
    final n = session.attempts;
    if (n > 0) {
      final leave = await confirm(
        context,
        title: 'End this drill?',
        message: n == 1
            ? 'Your answer will still count.'
            : 'Your $n answers will still count.',
        yes: 'End drill',
        no: 'Keep going',
      );
      if (!leave || !context.mounted) return;
    }
    onLeave();
  }

  @override
  Widget build(BuildContext context) {
    final streak = session.streak;
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close(context);
      },
      child: StepScaffold(
        title: run.id.title,
        onClose: () => _close(context),
        progressText:
            progressText ?? '${session.attempts} of ${run.level.items}',
        progress: run.level.items == 1
            ? null
            : (session.attempts / run.level.items).clamp(0, 1),
        exhibit: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.s,
              children: [
                // Empty below 3 but still a line high, so the card stays put.
                Text(
                  streak < 3 ? '' : '$streak in a row',
                  style: Theme.of(context).textTheme.labelMedium!.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: Space.xs),
            stimulus,
            const SizedBox(height: Space.m),
          ],
        ),
        body: switch (feedback) {
          final feedback? => _Reveal(
            key: ValueKey(session.attempts),
            child: feedback,
          ),
          null => const SizedBox.shrink(),
        },
        bottom: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.m),
          child: answers,
        ),
      ),
    );
  }
}

/// Scrolls feedback into view when it appears below the fold.
class _Reveal extends StatefulWidget {
  const _Reveal({super.key, required this.child});
  final Widget child;
  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || Scrollable.maybeOf(context) == null) return;
      Scrollable.ensureVisible(
        context,
        duration: motionOf(context, Motion.feedback),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      // A long replay is taller than the screen: its start matters most.
      Scrollable.ensureVisible(
        context,
        duration: motionOf(context, Motion.feedback),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Every drill widget has this shape and calls onFinished exactly once.
/// DrillScreen saves the result and shows the results screen.
typedef DrillFinished = void Function(
  DrillResult result,
  List<DrillMistake> mistakes,
);

/// Time spent, measured with the app's clock and stoppable.
class DrillClock {
  DrillClock(this._now);
  final DateTime Function() _now;
  Duration _banked = Duration.zero;
  DateTime? _since;

  bool get running => _since != null;

  Duration get elapsed {
    final since = _since;
    if (since == null) return _banked;
    final current = _now().difference(since);
    // The device clock can be set back while a drill runs.
    return current.isNegative ? _banked : _banked + current;
  }

  void start() => _since ??= _now();

  void stop() {
    _banked = elapsed;
    _since = null;
  }

  void restart() {
    _banked = Duration.zero;
    _since = _now();
  }
}

/// Session, clocks and one timer for the counting drills. Everything stops
/// while the app is in the background or something covers the drill, such as
/// the leave question.
mixin DrillRunner<W extends StatefulWidget>
    on State<W>, WidgetsBindingObserver {
  DrillRun get run;
  DrillFinished get onFinished;

  /// Called once, before the first build.
  void onStart();

  /// Called when the drill is halted, after the clocks have stopped.
  void onHalt() {}

  late final AppServices services;
  late final DrillSession session;

  /// Whole run, and the question on screen.
  late final DrillClock runClock, questionClock;
  final List<DrillMistake> mistakes = [];

  bool _started = false, _finished = false;
  bool _background = false, _halted = false;
  List<DrillClock> _stopped = const [];

  Timer? _timer;
  DrillClock? _timerClock;
  Duration _wait = Duration.zero;
  VoidCallback? _action;

  bool get halted => _halted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      services = AppScope.of(context);
      session = DrillSession(
        id: run.id,
        level: run.level,
        variant: run.variant,
      );
      runClock = DrillClock(services.now);
      questionClock = DrillClock(services.now);
      onStart();
    }
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state != AppLifecycleState.resumed;
    if (mounted && _started) setState(_update);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _update() {
    final covered = !(ModalRoute.isCurrentOf(context) ?? true);
    final halt = _background || covered;
    if (halt == _halted || _finished) return;
    _halted = halt;
    if (halt) {
      _stopped = [
        for (final c in [runClock, questionClock])
          if (c.running) c..stop(),
      ];
      if (_timerClock case final clock?) {
        clock.stop();
        _timer?.cancel();
      }
      onHalt();
    } else {
      for (final c in _stopped) {
        c.start();
      }
      if (_action != null) _arm();
    }
  }

  /// Runs [action] after [wait] of active time. Replaces an earlier call.
  void after(Duration wait, VoidCallback action) {
    cancelTimer();
    _wait = wait;
    _action = action;
    _timerClock = DrillClock(services.now);
    if (!_halted) _arm();
  }

  void _arm() {
    final clock = _timerClock!..start();
    final left = _wait - clock.elapsed;
    _timer = Timer(left.isNegative ? Duration.zero : left, () {
      final action = _action;
      cancelTimer();
      action?.call();
    });
  }

  void cancelTimer() {
    _timer?.cancel();
    _timer = null;
    _timerClock = null;
    _action = null;
  }

  void finish({required bool completed}) {
    if (_finished) return;
    _finished = true;
    cancelTimer();
    runClock.stop();
    questionClock.stop();
    onFinished(
      session.finish(
        at: services.now(),
        elapsed: runClock.elapsed,
        completed: completed,
      ),
      List.unmodifiable(mistakes),
    );
  }

  void leave() => finish(completed: false);
}

/// Elapsed time in tenths of a second. Repaints only while [clock] runs.
class ElapsedText extends StatefulWidget {
  const ElapsedText({super.key, required this.clock, required this.running});
  final DrillClock clock;
  final bool running;
  @override
  State<ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends State<ElapsedText> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ElapsedText old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (!widget.running) {
      _tick?.cancel();
      _tick = null;
    } else {
      _tick ??= Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = formatSeconds(widget.clock.elapsed);
    return Text(
      time,
      semanticsLabel: 'Time, $time',
      style: Theme.of(context).textTheme.displaySmall,
    );
  }
}

/// '1.2 s', or '30 s' for whole seconds when [short].
String formatSeconds(Duration d, {bool short = false}) {
  final tenths = d.inMilliseconds ~/ 100;
  return short && tenths % 10 == 0
      ? '${tenths ~/ 10} s'
      : '${tenths ~/ 10}.${tenths % 10} s';
}

/// What a full run at [level] needs to pass.
String levelGoal(DrillId id, DrillLevel level) {
  final median = level.maxMedian, target = level.target;
  final score = id == DrillId.deckCountdown
      ? 'the exact count'
      : '${level.pass} of ${level.items} right';
  return [
    'To pass: $score',
    if (median != null)
      ', half of them in ${formatSeconds(median, short: true)} or less',
    if (target != null) ' in ${formatSeconds(target, short: true)} or less',
    '.',
  ].join();
}

/// 'Best 94%, 1.2 s'. A countdown is about time, so it shows only that.
String bestLabel(DrillResult result) {
  if (result.id == DrillId.deckCountdown) {
    return result.correct > 0
        ? 'Best ${formatSeconds(result.elapsed)}'
        : 'No exact count yet';
  }
  final median = result.median;
  return 'Best ${(result.accuracy * 100).floor()}%'
      '${median == null ? '' : ', ${formatSeconds(median)}'}';
}

/// Where results for [id] at [level] are kept. Runs that lose their timers
/// under a screen reader are kept apart.
String variantOf(
  BuildContext context,
  DrillId id,
  DrillLevel level, {
  CountingSystem? system,
}) {
  final settings = SettingsScope.of(context);
  return drillVariant(
    id,
    system: system ?? settings.system,
    rules: settings.rules,
    level: level,
    selfPaced:
        MediaQuery.accessibleNavigationOf(context) &&
        (id == DrillId.cardFlash ||
            id == DrillId.runningCount ||
            level.answerLimit != null),
  );
}

/// [count] equal cards side by side, as large as the screen allows.
double drillCardWidth(BuildContext context, double available, {int count = 1}) {
  final screen = MediaQuery.sizeOf(context);
  final tallest = screen.height * 0.4 / PlayingCardView.aspect;
  final widest = count == 1
      ? available * 0.6
      : (available - Space.m * (count - 1)) / count;
  return [220.0, tallest, widest].reduce((a, b) => a < b ? a : b);
}

/// The full-width button at the bottom of a drill.
class DrillButton extends StatelessWidget {
  const DrillButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(onPressed: onPressed, child: Text(label)),
  );
}

/// The question over an answer control.
class DrillQuestion extends StatelessWidget {
  const DrillQuestion(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s),
    child: Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
  );
}

/// Bounds for answering a running count: 20 either side of zero and of
/// [start], doubled for two-level systems, and always wide enough.
(int, int) countRange(CountingSystem system, int start, int answer) {
  final reach = 20 * system.level;
  final values = [-reach, reach, start - reach, start + reach, answer]..sort();
  return (values.first, values.last);
}

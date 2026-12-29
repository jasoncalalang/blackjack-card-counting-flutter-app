import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Score, one plain sentence, the best so far and the mistakes.
class DrillResults extends StatelessWidget {
  const DrillResults({
    super.key,
    required this.run,
    required this.result,
    required this.mistakes,
    required this.status,
    this.best,
    required this.onAgain,
    required this.onDone,
    this.onNextLevel,
  });
  final DrillRun run;
  final DrillResult result;
  final List<DrillMistake> mistakes;

  /// After saving [result].
  final SkillStatus status;
  final DrillResult? best;
  final VoidCallback onAgain, onDone;
  final VoidCallback? onNextLevel; // null at the last level or if not passed

  bool get _countdown => result.id == DrillId.deckCountdown;

  /// Worth a mention only when enough answers were right.
  bool get _isBest => best?.at == result.at;
  bool get _newBest => _isBest && result.correct >= run.level.pass;

  String get _message {
    final level = run.level;
    if (!result.completed) {
      return 'You ended this one early, so it cannot set a best or pass the '
          'level.';
    }
    if (run.focus.isNotEmpty) return 'These were your hands to review.';
    if (level.number == 0) {
      return 'A run at your own pace is practice only. '
          'It does not pass a level.';
    }
    if (result.qualified) {
      return status == SkillStatus.mastered
          ? 'You have passed level ${level.number} on two days, '
                'so it is mastered.'
          : 'You passed level ${level.number}. '
                'Pass it on another day to master it.';
    }
    if (result.correct < level.pass) {
      return _countdown
          ? 'Get the count exact first, then work on your time.'
          : 'You need ${level.pass} right to pass. '
                'Accuracy first, speed follows.';
    }
    final target = level.target, median = level.maxMedian;
    if (target != null) {
      return 'The count was exact. The goal is '
          '${formatSeconds(target, short: true)} or less.';
    }
    return 'Accurate. To pass, answer half of them in '
        '${formatSeconds(median ?? Duration.zero, short: true)} or less.';
  }

  @override
  Widget build(BuildContext context) {
    final best = this.best;
    final median = result.median;
    final again = onNextLevel == null
        ? FilledButton(onPressed: onAgain, child: const Text('Go again'))
        : OutlinedButton(onPressed: onAgain, child: const Text('Go again'));
    final done = OutlinedButton(onPressed: onDone, child: const Text('Done'));
    return StepScaffold(
      title: run.id.title,
      onClose: onDone,
      body: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.l),
        child: ResultSummary(
          score: _countdown && result.attempts > 0
              ? formatSeconds(result.elapsed)
              : '${result.correct} of ${result.attempts}',
          message: _message,
          newBest: _newBest,
          comparison: best == null || _isBest ? null : bestLabel(best),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s,
            children: [
              if (_countdown)
                LabelValue('Count', result.correct > 0 ? 'Exact' : 'Not exact')
              else ...[
                if (median != null)
                  LabelValue('Typical answer time', formatSeconds(median)),
                LabelValue('Most in a row', '${result.bestStreak}'),
              ],
              if (mistakes.isNotEmpty) ...[
                const SizedBox(height: Space.s),
                const SectionTitle('Mistakes'),
                for (final m in mistakes) _Mistake(m),
              ],
            ],
          ),
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: TapGuard(
          fromStart: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s,
            children: [
              if (onNextLevel case final next?)
                FilledButton(
                  onPressed: next,
                  child: Text('Try level ${run.level.number + 1}'),
                ),
              if (largeText(context)) ...[
                again,
                done,
              ] else
                Row(
                  spacing: Space.s,
                  children: [
                    Expanded(child: again),
                    Expanded(child: done),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mistake extends StatelessWidget {
  const _Mistake(this.mistake);
  final DrillMistake mistake;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detail = 'Answer: ${mistake.answer}. You: ${mistake.given}.';
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mistake.question,
              semanticsLabel: spokenText(mistake.question),
              style: text.titleSmall,
            ),
            Text(
              detail,
              semanticsLabel: spokenText(detail),
              style: text.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

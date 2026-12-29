import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/decision_steps.dart';
import 'package:ace_count/features/learn/player/exhibits.dart';
import 'package:ace_count/features/learn/player/reading_steps.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

String _labels(String codes) =>
    PlayingCard.parseAll(codes).map((c) => c.label).join(' ');

/// A question and its answer in words, for the list of missed questions.
({String question, String answer}) inWords(LessonStep step) => switch (step) {
  ChoiceStep(:final prompt, :final options, :final correct, :final cards) => (
    question: [prompt, if (cards.isNotEmpty) _labels(cards)].join(' '),
    answer: options[correct],
  ),
  TagStep(:final cards, :final system) => (
    question: '${system.label} value of ${_labels(cards)}',
    answer: [
      for (final card in PlayingCard.parseAll(cards))
        signed(system.tag(card.rank)),
    ].join(', '),
  ),
  CountStep(:final groups, :final start, :final system) => (
    question:
        'Count ${_labels(groups.join(' '))}'
        '${start == 0 ? '' : ' from ${signed(start)}'}'
        '${system == CountingSystem.hiLo ? '' : ' in ${system.label}'}',
    answer: signed(countAnswer(step)),
  ),
  CancelStep(:final cards) => (
    question: 'Cancel pairs in ${_labels(cards)}',
    answer: signed(runningTotals(PlayingCard.parseAll(cards)).last),
  ),
  TrayStep(:final totalDecks, :final decksInTray) => (
    question: '${formatDecks(decksInTray)} of $totalDecks decks in the tray',
    answer: '${formatDecks(totalDecks - decksInTray)} left',
  ),
  TrueCountStep(:final running, :final decksLeft) => (
    question:
        'Running count ${signed(running)}, ${decksText(decksLeft)} left: '
        'what is the true count?',
    answer: signed(trueCountAnswer(step)),
  ),
  DecisionStep(:final cases) => (
    question: [
      for (final c in cases)
        '${_labels(c.hand)} against ${_labels(c.up)}'
            '${switch ((c.running, c.trueCount)) {
              (final running?, _) => ' at running ${signed(running)}, ${decksText(c.decksLeft!)} left',
              (_, final tc?) => ' at true ${signed(tc)}',
              _ => '',
            }}',
    ].join(', '),
    answer: [for (final c in cases) decisionAnswer(c).label].join(', '),
  ),
  InsuranceStep(:final trueCounts) => (
    question: 'Insurance at ${trueCounts.map(signed).join(', ')}',
    answer: [
      for (final tc in trueCounts) insuranceAnswer(tc) ? 'Take it' : 'No',
    ].join(', '),
  ),
  BetStep(:final trueCount, :final running, :final decksLeft) => (
    question: trueCount != null
        ? 'Bet at true count ${signed(trueCount)}'
        : 'Bet at running count ${signed(running!)}, ${decksText(decksLeft!)} left',
    answer: unitsText(betAnswer(step)),
  ),
  _ => (question: step.title, answer: ''),
};

class QuizResults extends StatelessWidget {
  const QuizResults({
    super.key,
    required this.lesson,
    required this.correct,
    required this.total,
    required this.passed,
    required this.missed,
    required this.next,
    required this.onClose,
    required this.onRetry,
    required this.onReview,
    required this.onOpenSteps,
    required this.onNextLesson,
  });

  final Lesson lesson;
  final Lesson? next;
  final int correct, total;
  final bool passed;
  final List<({LessonStep step, String review})> missed;
  final VoidCallback onClose, onRetry, onNextLesson, onOpenSteps;
  final ValueChanged<String> onReview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final next = this.next;
    return StepScaffold(
      title: lesson.title,
      onClose: onClose,
      progressText: 'Results',
      progress: 1,
      body: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StepTitle(passed ? 'Lesson done' : 'Not there yet'),
            const SizedBox(height: Space.m),
            Text('$correct of $total', style: text.displaySmall),
            const SizedBox(height: Space.s),
            Text(
              passed ? 'What you can do now' : 'You can retake this any time.',
              style: passed ? text.titleMedium : text.bodyLarge,
            ),
            if (passed)
              Text(lesson.outcome, style: text.bodyLarge)
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: onOpenSteps,
                  child: const Text('Go through the lesson'),
                ),
              ),
            if (missed.isNotEmpty) ...[
              const SizedBox(height: Space.xl),
              const SectionTitle('Worth another look'),
              for (final (:step, :review) in missed)
                _Missed(
                  step: step,
                  reviewTitle: _reviewTitle(review),
                  onReview: () => onReview(review),
                ),
            ],
            if (passed && lesson.links.isNotEmpty) ...[
              const SizedBox(height: Space.xl),
              const SectionTitle('Practise it'),
              for (final link in lesson.links)
                Padding(
                  padding: const EdgeInsets.only(top: Space.s),
                  child: OutlinedButton(
                    onPressed: () => openTarget(context, link),
                    child: Text(link.label, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ],
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: TapGuard(
          fromStart: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!passed)
                FilledButton(onPressed: onRetry, child: const Text('Try again'))
              else if (next != null)
                FilledButton(
                  onPressed: onNextLesson,
                  child: Text(
                    'Next lesson: ${next.title}',
                    textAlign: TextAlign.center,
                  ),
                ),
              passed && next == null
                  ? FilledButton(
                      onPressed: onClose,
                      child: const Text('Back to lessons'),
                    )
                  : TextButton(
                      onPressed: onClose,
                      child: const Text('Back to lessons'),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  String? _reviewTitle(String id) {
    for (final step in lesson.steps) {
      if (step.id == id) return step.title;
    }
    return null;
  }
}

class _Missed extends StatelessWidget {
  const _Missed({
    required this.step,
    required this.reviewTitle,
    required this.onReview,
  });
  final LessonStep step;
  final String? reviewTitle;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (:question, :answer) = inWords(step);
    return Padding(
      padding: const EdgeInsets.only(top: Space.m),
      child: AcePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              question,
              semanticsLabel: spokenText(question),
              style: text.bodyLarge,
            ),
            const SizedBox(height: Space.xs),
            Text(
              'Answer: $answer',
              semanticsLabel: spokenText('Answer: $answer'),
              style: text.titleSmall,
            ),
            if (step case ChoiceStep(:final explanation))
              Text(explanation, semanticsLabel: spokenText(explanation)),
            if (reviewTitle case final title?)
              TextButton(onPressed: onReview, child: Text('Review: $title')),
          ],
        ),
      ),
    );
  }
}

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the player tells the step on screen: where it sits in the lesson, how
/// to leave it, and where to report the learner's first answer.
class StepHost extends InheritedWidget {
  const StepHost({
    super.key,
    required this.title,
    required this.progressText,
    required this.progress,
    required this.quiz,
    required this.free,
    required this.lessonTable,
    required this.nextLabel,
    required this.onClose,
    required this.onNext,
    required this.onAnswered,
    this.onBack,
    this.onTakeQuiz,
    this.onOpenSteps,
    this.note,
    required super.child,
  });

  final String title, progressText;
  final double progress;

  /// One try and an explanation at once, instead of two tries.
  final bool quiz;

  /// The learner has been past this step before, so they may skip it.
  final bool free;
  final bool lessonTable;
  final String nextLabel;
  final VoidCallback onClose, onNext;

  /// Called once per step, true when every first try was right.
  final ValueChanged<bool> onAnswered;
  final VoidCallback? onBack, onTakeQuiz, onOpenSteps;
  final String? note;

  static StepHost of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StepHost>()!;

  @override
  bool updateShouldNotify(StepHost old) => true;
}

/// Layout shared by every step type. There is one filled button: it runs
/// [onPrimary] while the step needs something, and moves on once [done].
class StepFrame extends StatelessWidget {
  const StepFrame({
    super.key,
    required this.title,
    this.exhibit,
    this.figure,
    this.body = const [],
    this.actions,
    this.feedback,
    required this.done,
    this.primaryLabel,
    this.onPrimary,
    this.needsAnswer = false,
    this.question,
    this.tryAgain = false,
  });

  final String title;
  final Widget? exhibit, actions, feedback;

  /// What the question is about, such as its numbers or a chart. It comes
  /// after the first paragraph, or beside the text where there is room, so that
  /// a short screen still shows it.
  final Widget? figure;
  final List<Widget> body;
  final bool done;
  final String? primaryLabel;
  final VoidCallback? onPrimary;

  /// The main button is the check, waiting for an answer to be set.
  final bool needsAnswer;

  /// Which of several questions in this step is on screen.
  final Object? question;

  /// [feedback] is a hint for another try. It goes next to what the question
  /// is about, so that a short screen can show both.
  final bool tryAgain;

  @override
  Widget build(BuildContext context) {
    final host = StepHost.of(context);
    final onPrimary = this.onPrimary;
    final text = Theme.of(context).textTheme;
    final large = largeText(context);
    final beside = StepScaffold.splits(context);
    final exhibit = this.exhibit ?? (beside ? figure : null);
    final hint = tryAgain ? feedback : null;
    // The hint scrolls into view together with what it is about.
    Widget withHint(Widget subject) => Reveal(
      token: hint?.key,
      endFirst: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          subject,
          if (hint != null) ...[const SizedBox(height: Space.l), hint],
        ],
      ),
    );
    final hintUnderExhibit = exhibit != null && !beside;
    final ownFigure = figure != null && exhibit != figure;
    final parts = [
      ...body.take(1),
      if (ownFigure) hintUnderExhibit ? figure! : withHint(figure!),
      if (hint != null && !hintUnderExhibit && !ownFigure)
        Reveal(key: hint.key, child: hint),
      ...body.skip(1),
      if (feedback case final feedback? when hint == null)
        Reveal(key: feedback.key, child: feedback),
    ];
    // Touches wait whenever the buttons change what they do.
    Widget guarded(Widget child) => TapGuard(
      token: (done, primaryLabel, question, feedback?.key),
      fromStart: true,
      child: child,
    );
    final secondary = [
      if (host.onBack case final back?)
        TextButton(onPressed: back, child: const Text('Back')),
      if (host.free && !done)
        TextButton(onPressed: host.onNext, child: const Text('Skip')),
    ];
    final primary = FilledButton(
      onPressed: onPrimary ?? (done ? host.onNext : null),
      child: Text(
        onPrimary != null || needsAnswer
            ? primaryLabel ?? host.nextLabel
            : host.nextLabel,
        textAlign: TextAlign.center,
      ),
    );
    return StepScaffold(
      title: host.title,
      onClose: host.onClose,
      progressText: host.progressText,
      progress: host.progress,
      question: question,
      exhibit: exhibit == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.l),
              child: Center(
                child: hintUnderExhibit
                    ? withHint(Center(child: FadeUp(child: exhibit)))
                    : FadeUp(child: exhibit),
              ),
            ),
      // Guarded too: a hint moves the answers below it.
      body: guarded(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepTitle(title),
              if (host.lessonTable) ...[
                const SizedBox(height: Space.s),
                Text(
                  'Lesson table: ${GameRules.lesson.decks} decks, '
                  '${GameRules.lesson.hitSoft17 ? 'H17' : 'S17'}',
                  style: text.labelMedium,
                ),
              ],
              if (host.note case final note?) ...[
                const SizedBox(height: Space.s),
                Text(note, style: text.bodyMedium),
              ],
              for (final child in parts)
                // A quiz question may already be the title.
                if (!(child is Prose && child.text == title)) ...[
                  const SizedBox(height: Space.l),
                  child,
                ],
              if (host.onTakeQuiz case final takeQuiz?) ...[
                const SizedBox(height: Space.l),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: takeQuiz,
                    child: const Text('I know this: take the quiz'),
                  ),
                ),
              ],
              if (host.onOpenSteps case final openSteps?) ...[
                const SizedBox(height: Space.l),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: openSteps,
                    child: const Text('Go through the lesson'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.only(top: Space.m),
        child: guarded(
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (actions case final actions?) ...[
                actions,
                const SizedBox(height: Space.m),
              ],
              // Large text leaves no room beside the main button.
              if (large) ...secondary,
            ],
          ),
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.only(bottom: Space.m),
        child: guarded(
          large
              ? primary
              : Row(
                  spacing: Space.s,
                  children: [
                    ...secondary,
                    Expanded(child: primary),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Header that takes screen reader focus when a new step appears.
class StepTitle extends StatelessWidget {
  const StepTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => FocusOnAppear(
    child: Semantics(
      header: true,
      child: Text(
        text,
        semanticsLabel: spokenText(text),
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    ),
  );
}

/// Fades in and rises a little when it first appears.
class FadeUp extends StatelessWidget {
  const FadeUp({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = motionOf(context, Motion.feedback);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, Space.s * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Lesson prose; a blank line separates paragraphs.
class Prose extends StatelessWidget {
  const Prose(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, paragraph) in text.split('\n\n').indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : Space.m),
          child: Text(
            paragraph,
            semanticsLabel: spokenText(paragraph),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
    ],
  );
}

/// Shown beside true count work when the learner's own setting drops the
/// fraction, because lessons always round down.
class RoundingNote extends StatelessWidget {
  const RoundingNote({super.key});

  @override
  Widget build(BuildContext context) =>
      SettingsScope.of(context).rounding == TrueCountRounding.truncate
      ? Text(
          'Lessons round down',
          style: Theme.of(context).textTheme.labelMedium,
        )
      : const SizedBox.shrink();
}

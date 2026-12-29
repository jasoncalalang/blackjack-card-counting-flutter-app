import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/content/lessons.dart';
import 'package:ace_count/features/learn/next_up.dart';
import 'package:ace_count/features/learn/player/lesson_player.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/stores.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// 'Step 4 of 9', 'Quiz to do', 'Done', or null when not started.
String? lessonState(Lesson lesson, LessonProgress progress) {
  if (progress.completed) return 'Done';
  final id = progress.stepId;
  if (id == null) return null;
  if (progress.furthest == quizStepId) return 'Quiz to do';
  final at = lesson.steps.indexWhere((s) => s.id == id);
  return 'Step ${at < 0 ? 1 : at + 1} of ${lesson.steps.length}';
}

double _fraction(Lesson lesson, LessonProgress progress) {
  if (progress.completed || progress.furthest == quizStepId) return 1;
  final at = lesson.steps.indexWhere((s) => s.id == progress.stepId);
  return at < 0 ? 0 : at / lesson.steps.length;
}

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, this.course});

  /// The lessons to list; the built-in course when null.
  final List<Lesson>? course;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String? _selected;

  void _open(Lesson lesson, {bool quizOnly = false, bool steps = false}) =>
      Navigator.of(context).pushNamed(
        AppRoutes.lesson,
        arguments: LessonArgs(lesson.id, quizOnly: quizOnly, steps: steps),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = SettingsScope.of(context);
    final course = widget.course ?? lessons;
    return DestinationScaffold(
      title: 'Learn',
      body: ListenableBuilder(
        listenable: Listenable.merge([services.progress, services.stats]),
        builder: (context, _) {
          final progress = services.progress;
          final started = startedLesson(course, progress);
          final current = started ?? nextCoreLesson(course, progress);
          final next = nextUp(
            lessons: course,
            progress: progress,
            stats: services.stats,
            settings: settings,
          );
          return LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 840;
              final shown = wide
                  ? course.where((l) => l.id == _selected).firstOrNull ??
                        current ??
                        course.firstOrNull
                  : null;
              final list = ListView(
                padding: const EdgeInsets.symmetric(vertical: Space.l),
                children: [
                  ContentWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ContinuePanel(
                          lesson: current,
                          progress: current == null
                              ? const LessonProgress()
                              : progress.of(current.id),
                          anyDone: course.any(
                            (l) => progress.of(l.id).completed,
                          ),
                          onOpen: _open,
                        ),
                        if (next is! NextLesson) ...[
                          const SizedBox(height: Space.m),
                          _NextUpPanel(next),
                        ],
                        const SizedBox(height: Space.xl),
                        const SectionTitle('Lessons'),
                        const SizedBox(height: Space.s),
                      ],
                    ),
                  ),
                  for (final lesson in course)
                    ContentWidth(
                      child: _LessonRow(
                        lesson: lesson,
                        progress: progress.of(lesson.id),
                        buildsOn: _buildsOn(course, lesson, progress),
                        selected: lesson.id == shown?.id,
                        onTap: wide
                            ? () => setState(() => _selected = lesson.id)
                            : () => _open(lesson),
                        onQuiz: wide || progress.of(lesson.id).completed
                            ? null
                            : () => _open(lesson, quizOnly: true),
                      ),
                    ),
                ],
              );
              if (shown == null) return list;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 360, child: list),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: Space.xl),
                      child: ContentWidth(
                        max: Space.proseMax,
                        child: _Overview(
                          lesson: shown,
                          progress: progress.of(shown.id),
                          buildsOn: _buildsOn(course, shown, progress),
                          onOpen: _open,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// 'Builds on lesson 4' while an earlier lesson it relies on is unfinished.
String? _buildsOn(List<Lesson> course, Lesson lesson, ProgressStore progress) {
  if (progress.of(lesson.id).completed) return null;
  final open = [
    for (final other in course)
      if (lesson.bestAfter.contains(other.id) &&
          !progress.of(other.id).completed)
        other.number,
  ];
  return switch (open) {
    [] => null,
    [final only] => 'Builds on lesson $only',
    [...final rest, final last] =>
      'Builds on lessons ${rest.join(', ')} and $last',
  };
}

typedef _Open = void Function(Lesson lesson, {bool quizOnly, bool steps});

/// As the last lessons open it: with Hi-Lo and the plays that depend on the
/// count, which the course has taught by now.
const _afterCourse = TableArgs(
  TablePreset.followAlong,
  system: CountingSystem.hiLo,
  deviations: true,
);

class _ContinuePanel extends StatelessWidget {
  const _ContinuePanel({
    required this.lesson,
    required this.progress,
    required this.anyDone,
    required this.onOpen,
  });
  final Lesson? lesson;
  final LessonProgress progress;
  final bool anyDone;
  final _Open onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final lesson = this.lesson;
    if (lesson == null) {
      return AcePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('You have finished the course', style: text.headlineSmall),
            const SizedBox(height: Space.m),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pushNamed(AppRoutes.table, arguments: _afterCourse),
              child: const Text('Go to the table'),
            ),
          ],
        ),
      );
    }
    final state = lessonState(lesson, progress);
    return AcePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            state != null
                ? 'Continue'
                : anyDone
                ? 'Next lesson'
                : 'Start here',
            style: text.labelMedium,
          ),
          const SizedBox(height: Space.xs),
          Text(lesson.title, style: text.headlineSmall),
          const SizedBox(height: Space.xs),
          Text(state ?? lesson.summary, style: text.bodyMedium),
          if (state != null) ...[
            const SizedBox(height: Space.m),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: _fraction(lesson, progress),
              ),
            ),
          ],
          const SizedBox(height: Space.m),
          FilledButton(
            onPressed: () => onOpen(lesson),
            child: Text(state == null ? 'Start' : 'Continue'),
          ),
        ],
      ),
    );
  }
}

class _NextUpPanel extends StatelessWidget {
  const _NextUpPanel(this.next);
  final NextUp next;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (title, detail, route, arguments) = switch (next) {
      NextLesson(:final lesson) => (
        lesson.title,
        lesson.summary,
        AppRoutes.lesson,
        LessonArgs(lesson.id) as Object,
      ),
      NextDrill(:final args, :final after) => (
        args.level == null
            ? args.id.title
            : '${args.id.title}, level ${args.level}',
        after == null
            ? args.id.trains
            : 'Practise what lesson ${after.number} taught',
        AppRoutes.drill,
        args,
      ),
      NextTable(:final preset) => (
        preset.title,
        'Practice table',
        AppRoutes.table,
        // Suggested only after the course and the drills.
        TableArgs(preset, deviations: preset == TablePreset.followAlong),
      ),
    };
    return AcePanel(
      onTap: () => Navigator.of(context).pushNamed(route, arguments: arguments),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Next up', style: text.labelMedium),
                Text(title, style: text.titleMedium),
                Text(detail, style: text.bodyMedium),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.lesson,
    required this.progress,
    required this.buildsOn,
    required this.selected,
    required this.onTap,
    required this.onQuiz,
  });
  final Lesson lesson;
  final LessonProgress progress;
  final String? buildsOn;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onQuiz;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = lessonState(lesson, progress);
    final meta = [
      if (lesson.optional) 'Optional',
      '${lesson.minutes} min',
    ].join(', ');
    return Row(
      children: [
        Expanded(
          child: Semantics(
            selected: selected,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.m),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: Space.xxl),
                      child: Text(
                        '${lesson.number}',
                        style: text.titleMedium!.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(lesson.title, style: text.titleMedium),
                          Text(lesson.summary, style: text.bodyMedium),
                          const SizedBox(height: Space.xs),
                          Wrap(
                            spacing: Space.m,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(meta, style: text.bodySmall),
                              if (state != null)
                                _StateLabel(state, done: progress.completed),
                              if (buildsOn case final note?)
                                Text(note, style: text.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (selected) const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onQuiz != null)
          IconButton(
            tooltip: 'I know ${lesson.title}: take the quiz',
            onPressed: onQuiz,
            icon: const Icon(Icons.quiz_outlined),
          ),
      ],
    );
  }
}

class _StateLabel extends StatelessWidget {
  const _StateLabel(this.label, {required this.done});
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!;
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              done ? Icons.done_all : Icons.timelapse_outlined,
              size: Space.l,
              color: done ? AceColors.of(context).right : null,
            ),
          ),
          TextSpan(text: ' $label'),
        ],
      ),
      style: style,
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.lesson,
    required this.progress,
    required this.buildsOn,
    required this.onOpen,
  });
  final Lesson lesson;
  final LessonProgress progress;
  final String? buildsOn;
  final _Open onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = lessonState(lesson, progress);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Lesson ${lesson.number}: ${lesson.title}'),
        const SizedBox(height: Space.s),
        Text(lesson.summary, style: text.bodyLarge),
        const SizedBox(height: Space.l),
        LabelValue('Time', 'About ${lesson.minutes} minutes'),
        LabelValue('Steps', '${lesson.steps.length}, then a quiz'),
        if (state != null) LabelValue('Progress', state),
        if (progress.attempts > 0)
          LabelValue(
            'Best quiz',
            '${progress.quizBest} of ${lesson.quiz.length}',
          ),
        if (buildsOn case final note?) ...[
          const SizedBox(height: Space.s),
          Text(note, style: text.bodyMedium),
        ],
        const SizedBox(height: Space.l),
        Text('What you will be able to do', style: text.titleSmall),
        Text(lesson.outcome, style: text.bodyLarge),
        const SizedBox(height: Space.xl),
        FilledButton(
          onPressed: () => onOpen(lesson),
          child: Text(
            progress.completed
                ? 'Go through it again'
                : progress.furthest == quizStepId
                ? 'Take the quiz'
                : state == null
                ? 'Start lesson'
                : 'Carry on',
          ),
        ),
        if (!progress.completed)
          // At the quiz, the main button already goes there.
          progress.furthest == quizStepId
              ? TextButton(
                  onPressed: () => onOpen(lesson, steps: true),
                  child: const Text('Go through the lesson'),
                )
              : TextButton(
                  onPressed: () => onOpen(lesson, quizOnly: true),
                  child: const Text('I know this: take the quiz'),
                ),
      ],
    );
  }
}

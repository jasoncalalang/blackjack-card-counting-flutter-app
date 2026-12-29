import 'dart:math';

import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/quiz_results.dart';
import 'package:ace_count/features/learn/player/step_frame.dart';
import 'package:ace_count/features/learn/player/step_view.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Stored instead of a step id while the learner is at the quiz.
const String quizStepId = 'quiz';

/// Correct answers needed to finish a lesson.
const int quizPass = 4;

enum _Phase { steps, quiz, results, review }

/// Plays [lesson]: its steps, then the quiz, then the results. The place is
/// saved on every step, by step id.
class LessonPlayer extends StatefulWidget {
  const LessonPlayer({
    super.key,
    required this.lesson,
    this.next,
    this.quizOnly = false,
    this.openSteps = false,
  });
  final Lesson lesson;
  final Lesson? next;

  /// Go straight to the quiz. The saved place in the lesson is kept unless
  /// the quiz is passed.
  final bool quizOnly;

  /// Open the steps even when only the quiz is left.
  final bool openSteps;

  @override
  State<LessonPlayer> createState() => _LessonPlayerState();
}

class _QuizTurn {
  _QuizTurn(this.item, this.step, {required this.first});
  final QuizItem item;
  final LessonStep step;
  final bool first; // not a repeat of a missed question
}

class _LessonPlayerState extends State<LessonPlayer> {
  late final AppServices _services = AppScope.of(context);
  late final Random _random = _services.newRandom();
  late bool _keepPlace = widget.quizOnly;
  var _phase = _Phase.steps;

  int _index = 0;

  /// Steps before this one may be skipped, because they were done already.
  int _reached = 0;

  /// Every place in the lesson, in order.
  late final List<String> _places = [
    for (final step in _lesson.steps) step.id,
    quizStepId,
  ];

  List<_QuizTurn> _turns = [];
  int _turn = 0;
  int _attempt = 0;

  /// The quiz opened without its lesson, which may be long ago.
  bool _resumedQuiz = false;
  int _correct = 0;
  bool? _answer;
  List<({LessonStep step, String review})> _missed = [];
  LessonStep? _review;

  Lesson get _lesson => widget.lesson;

  @override
  void initState() {
    super.initState();
    final saved = _services.progress.of(_lesson.id);
    final atQuiz = saved.furthest == quizStepId && !saved.completed;
    _index = _savedStep;
    _reached = saved.completed
        ? _lesson.steps.length
        : max(_index, _places.indexOf(saved.furthest ?? ''));
    if (widget.quizOnly) {
      _startQuiz();
    } else if (atQuiz && !widget.openSteps) {
      _resumedQuiz = true;
      _startQuiz();
    } else {
      // Saving notifies listeners, which must not happen during a build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _save(opening: true);
      });
    }
  }

  /// The step the learner was on; the first one when at the quiz.
  int get _savedStep {
    final saved = _services.progress.of(_lesson.id).stepId;
    return max(0, _lesson.steps.indexWhere((s) => s.id == saved));
  }

  void _save({bool opening = false}) {
    if (_keepPlace) return;
    final id = switch (_phase) {
      _Phase.steps => _lesson.steps[_index].id,
      _ => quizStepId,
    };
    _services.progress.setStep(
      _lesson.id,
      id,
      order: _places,
      opening: opening,
    );
  }

  /// [from] makes a second tap on the same button harmless.
  void _nextStep(int from) {
    if (_phase != _Phase.steps || from != _index) return;
    setState(() {
      if (_index == _lesson.steps.length - 1) {
        _reached = _lesson.steps.length;
        _startQuiz();
      } else {
        _index++;
        _reached = max(_reached, _index);
      }
    });
    _save();
  }

  void _previousStep() {
    setState(() => _index = max(0, _index - 1));
    _save();
  }

  void _skipToQuiz() => setState(() {
    _keepPlace = true;
    _startQuiz();
  });

  /// Back to the steps: from the start, or from the step the learner was on
  /// last. The quiz stays within reach.
  void _openSteps() {
    setState(() {
      _index = _savedStep;
      _phase = _Phase.steps;
      _keepPlace = false;
      _resumedQuiz = false;
      _reached = max(_reached, _index);
    });
    _save();
  }

  void _startQuiz() {
    _phase = _Phase.quiz;
    _attempt++;
    _turn = 0;
    _correct = 0;
    _answer = null;
    _missed = [];
    _turns = [
      for (final item in _lesson.quiz)
        _QuizTurn(item, resolveStep(item.step, _random), first: true),
    ]..shuffle(_random);
  }

  void _answered(bool ok) {
    if (_phase != _Phase.quiz || _answer != null) return;
    final turn = _turns[_turn];
    setState(() {
      _answer = ok;
      if (ok && turn.first) _correct++;
      if (ok) return;
      if (turn.first) {
        _missed.add((step: turn.step, review: turn.item.review));
      }
      if (_lesson.quizUntilRight) {
        _turns.add(
          _QuizTurn(
            turn.item,
            resolveStep(turn.item.step, _random),
            first: false,
          ),
        );
      }
    });
  }

  bool get _passed => _lesson.quizUntilRight || _correct >= quizPass;

  void _nextQuestion(int from) {
    if (_phase != _Phase.quiz || from != _turn || _answer == null) return;
    final finished = _turn == _turns.length - 1;
    setState(() {
      if (finished) {
        _phase = _Phase.results;
      } else {
        _turn++;
        _answer = null;
      }
    });
    if (!finished) return;
    _services.progress.recordQuiz(
      _lesson.id,
      correct: _correct,
      passed: _passed,
    );
    if (_passed) {
      _keepPlace = false;
      _reached = _lesson.steps.length;
      _save();
    }
  }

  void _openReview(String id) {
    final at = _lesson.steps.indexWhere((s) => s.id == id);
    if (at < 0) return;
    setState(() {
      _review = _lesson.steps[at];
      _phase = _Phase.review;
    });
  }

  void _close() => Navigator.of(context).maybePop();

  /// A quiz starts again from its first question, so leaving loses answers.
  bool get _midQuiz => _phase == _Phase.quiz && (_turn > 0 || _answer != null);

  Future<void> _backed() async {
    if (_phase == _Phase.review) {
      setState(() => _phase = _Phase.results);
      return;
    }
    final leave = await confirm(
      context,
      title: 'Leave the quiz?',
      message:
          'Your answers so far are not kept. The quiz starts again next '
          'time.',
      yes: 'Leave quiz',
      no: 'Keep going',
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !_midQuiz && _phase != _Phase.review,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _backed();
    },
    child: _screen(),
  );

  Widget _screen() => switch (_phase) {
    _Phase.steps => _buildStep(),
    _Phase.quiz => _buildQuiz(),
    _Phase.review => _buildReview(),
    _Phase.results => QuizResults(
      lesson: _lesson,
      next: widget.next,
      correct: _correct,
      total: _lesson.quiz.length,
      passed: _passed,
      missed: _missed,
      onClose: _close,
      onRetry: () => setState(_startQuiz),
      onReview: _openReview,
      onOpenSteps: _openSteps,
      onNextLesson: () => Navigator.of(context).pushReplacementNamed(
        AppRoutes.lesson,
        arguments: LessonArgs(widget.next!.id),
      ),
    ),
  };

  Widget _buildStep() {
    final step = _lesson.steps[_index];
    final index = _index;
    final count = _lesson.steps.length;
    final last = index == count - 1;
    final done = _services.progress.of(_lesson.id).completed;
    return StepHost(
      title: _lesson.title,
      progressText: '${index + 1} of $count',
      progress: (index + 1) / count,
      quiz: false,
      free: index < _reached,
      lessonTable: _lesson.lessonTable,
      nextLabel: last ? 'Take the quiz' : 'Continue',
      onClose: _close,
      onBack: index == 0 ? null : _previousStep,
      onNext: () => _nextStep(index),
      onAnswered: (_) {},
      onTakeQuiz: index == 0 && !done ? _skipToQuiz : null,
      child: StepView(step, key: ValueKey(step.id)),
    );
  }

  Widget _buildQuiz() {
    final turn = _turns[_turn];
    final index = _turn;
    final total = _lesson.quiz.length;
    final last = index == _turns.length - 1;
    return StepHost(
      title: _lesson.title,
      progressText: turn.first ? 'Quiz, ${index + 1} of $total' : 'Quiz, again',
      progress: (index + 1) / _turns.length,
      quiz: true,
      free: false,
      lessonTable: _lesson.lessonTable,
      nextLabel: last ? 'See results' : 'Next question',
      note: !turn.first
          ? 'You missed this one before.'
          : index > 0
          ? null
          : _lesson.quizUntilRight
          ? 'Quiz. Missed questions come back until you have them right.'
          : 'Quiz. One try each, and $quizPass of $total to pass.',
      onClose: _close,
      onNext: () => _nextQuestion(index),
      onAnswered: _answered,
      onOpenSteps: _resumedQuiz && index == 0 && _answer == null
          ? _openSteps
          : null,
      child: StepView(turn.step, key: ValueKey('$_attempt $index')),
    );
  }

  Widget _buildReview() => StepHost(
    title: _lesson.title,
    progressText: 'Review',
    progress: 1,
    quiz: false,
    free: true,
    lessonTable: _lesson.lessonTable,
    nextLabel: 'Back to results',
    onClose: _close,
    onNext: _close,
    onAnswered: (_) {},
    child: StepView(_review!, key: ValueKey('review ${_review!.id}')),
  );
}

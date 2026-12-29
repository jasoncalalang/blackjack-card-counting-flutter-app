import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

QuizItem _question(int n, {String review = 'one.tags'}) => QuizItem(
  ChoiceStep(
    'one.q$n',
    'Question $n',
    'Pick the right one, $n',
    const ['Right one', 'Wrong one'],
    0,
    'Because of reason $n.',
  ),
  review: review,
);

/// Small lesson that needs no strategy code.
Lesson fakeLesson({
  String id = 'one',
  int number = 1,
  String title = 'Lesson one',
  bool quizUntilRight = false,
  bool optional = false,
  List<String> bestAfter = const [],
  List<LaunchTarget> links = const [
    LaunchTarget.drill('Practise it', DrillArgs(DrillId.cardFlash, level: 1)),
  ],
}) => Lesson(
  id: id,
  number: number,
  title: title,
  summary: 'What $title is about.',
  minutes: 3,
  bestAfter: bestAfter,
  outcome: 'You can do $title.',
  links: links,
  optional: optional,
  quizUntilRight: quizUntilRight,
  steps: const [
    ExplainStep('one.hello', 'Hello', 'Read this.'),
    TagStep('one.tags', 'Three cards', '5h Ah 8c', note: 'All three groups.'),
    CountStep('one.count', 'Count them', ['5h Kd 2c'], note: 'One is left.'),
    LaunchStep(
      'one.go',
      'Now drill it',
      'A short drill.',
      LaunchTarget.drill('Open drill', DrillArgs(DrillId.cardFlash, level: 1)),
    ),
  ],
  quiz: [for (var n = 1; n <= 5; n++) _question(n)],
);

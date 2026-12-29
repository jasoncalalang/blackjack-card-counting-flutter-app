import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/content/l01_why_it_works.dart';
import 'package:ace_count/features/learn/content/l02_blackjack_basics.dart';
import 'package:ace_count/features/learn/content/l03_card_values.dart';
import 'package:ace_count/features/learn/content/l04_running_count.dart';
import 'package:ace_count/features/learn/content/l05_cancelling.dart';
import 'package:ace_count/features/learn/content/l06_true_count.dart';
import 'package:ace_count/features/learn/content/l07_basic_strategy.dart';
import 'package:ace_count/features/learn/content/l08_bet_sizing.dart';
import 'package:ace_count/features/learn/content/l09_deviations.dart';
import 'package:ace_count/features/learn/content/l10_bankroll_risk.dart';
import 'package:ace_count/features/learn/content/l11_at_the_table.dart';
import 'package:ace_count/features/learn/content/l12_conduct_legal.dart';
import 'package:ace_count/features/learn/content/l13_other_systems.dart';

/// Every lesson in teaching order: 12 core lessons, then the optional one.
List<Lesson> get lessons => const [
  whyItWorksLesson,
  blackjackBasicsLesson,
  cardValuesLesson,
  runningCountLesson,
  cancellingLesson,
  trueCountLesson,
  basicStrategyLesson,
  betSizingLesson,
  deviationsLesson,
  bankrollRiskLesson,
  atTheTableLesson,
  conductLegalLesson,
  otherSystemsLesson,
];

Lesson? lessonById(String id) {
  for (final lesson in lessons) {
    if (lesson.id == id) return lesson;
  }
  return null;
}

import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/ui/app_text.dart';

const bankrollRiskLesson = Lesson(
  id: 'bankroll_risk',
  number: 10,
  title: 'Bankroll and risk',
  summary: 'Why good play can lose for a long time.',
  minutes: 5,
  bestAfter: ['bet_sizing'],
  lessonTable: true,
  outcome: 'You know how large the swings are and why a small edge is not safe money.',
  steps: [
    ExplainStep(
      'bankroll_risk.small_edge',
      'Small edge, big swings',
      'Imagine a 1% edge on every hand, betting 10 chips each time.\n\nOver 100 hands you expect to be 10 chips up. The usual swing is about 115 chips either way.',
      terms: ['variance'],
      note: 'A simple example: flat bets, with a standard deviation of 1.15 bets per hand.',
    ),
    ChoiceStep(
      'bankroll_risk.guess',
      'Take a guess',
      'With that edge, how often are you still behind after 100 hands?',
      ['About 1%', 'About 10%', 'About 47%'],
      2,
      'Nearly half the time. Over 100 hands, luck is far bigger than the edge.',
      shuffle: false,
    ),
    ExplainStep(
      'bankroll_risk.long_run',
      'The long run is long',
      'This is how often you would still be behind in the same example. A good player can lose for a long time.',
      exhibit: BarsExhibit([
        (label: '100 hands', value: 47, text: '47%'),
        (label: '1,000 hands', value: 39, text: '39%'),
        (label: '10,000 hands', value: 19, text: '19%'),
      ], note: 'Chance of being behind, with a 1% edge and flat bets.'),
    ),
    ExplainStep(
      'bankroll_risk.ruin',
      'Can your bankroll survive?',
      'Your bankroll must last through the swings. In the same example, this is the chance of losing it all in the end.',
      exhibit: BarsExhibit([
        (label: '50 bets', value: 47, text: '47%'),
        (label: '100 bets', value: 22, text: '22%'),
        (label: '200 bets', value: 5, text: '5%'),
      ], note: 'Chance of eventually losing a bankroll of this many bets.'),
      terms: ['bankroll', 'risk_of_ruin'],
    ),
    ChoiceStep(
      'bankroll_risk.ruin_check',
      'Same edge, two bankrolls',
      'Same edge. Which bankroll is more likely to survive?',
      ['200 bets', '50 bets', 'No difference'],
      0,
      'Risk of ruin falls fast as the bankroll grows: about 47% at 50 bets, 5% at 200.',
    ),
    ExplainStep(
      'bankroll_risk.spread_risk',
      'Bigger bets, bigger swings',
      'Your biggest bets do most of the winning and losing. With a 1 to 8 spread, think in maximum bets, not minimum ones.\n\n100 maximum bets is 800 units. The true count decides when to bet big, never your losses.',
      terms: ['spread', 'unit'],
    ),
    ChoiceStep(
      'bankroll_risk.mistakes',
      'The cost of mistakes',
      'Your edge is about 1%. You make frequent playing errors. What happens?',
      [
        'The edge can disappear',
        'Nothing, counting covers it',
        'It averages out in your favour',
      ],
      0,
      'The edge is so small that frequent errors can use it all up.',
    ),
    ExplainStep(
      'bankroll_risk.real_life',
      'Real money, real limits',
      'Only play with money you can afford to lose. Never borrow to play, and never play to fix a money problem. If it stops being fun, stop.\n\n${AppText.help}',
      callout: true,
    ),
  ],
  quiz: [
    QuizItem(
      ChoiceStep(
        'bankroll_risk.q1',
        'A losing weekend',
        'A skilled counter loses over a weekend. What is the most likely reason?',
        ['Ordinary bad luck', 'The count is broken', 'The casino cheated'],
        0,
        'A weekend is far too few hands for a small edge to show. Losing over that many is common.',
      ),
      review: 'bankroll_risk.long_run',
    ),
    QuizItem(
      ChoiceStep(
        'bankroll_risk.q2',
        'The size of the edge',
        'What is a realistic edge for a skilled counter?',
        ['About 0.5% to 1.5%', 'About 10%', 'About 50%'],
        0,
        'It is small, and it takes good play and a good betting spread to reach it.',
        shuffle: false,
      ),
      review: 'bankroll_risk.small_edge',
    ),
    QuizItem(
      ChoiceStep(
        'bankroll_risk.q3',
        'A small bankroll',
        'The fewer bets in your bankroll, the...',
        [
          'Higher the risk of losing it all',
          'Lower the risk of losing it all',
          'Same risk either way',
        ],
        0,
        'A short run of bad luck can finish a small bankroll before the edge has time to show.',
      ),
      review: 'bankroll_risk.ruin',
    ),
    QuizItem(
      ChoiceStep(
        'bankroll_risk.q4',
        'Betting when you are down',
        'You are down. What should the next bet follow?',
        ['The true count', 'Your losses', 'Your mood'],
        0,
        'Chasing losses means bigger bets with no better odds.',
      ),
      review: 'bankroll_risk.spread_risk',
    ),
    QuizItem(
      ChoiceStep(
        'bankroll_risk.q5',
        'Money to play with',
        'Money for playing should be...',
        [
          'Money you can afford to lose',
          'Rent money you will win back',
          'A loan',
        ],
        0,
        'You can lose all of it, even when you play well.',
      ),
      review: 'bankroll_risk.real_life',
    ),
  ],
);

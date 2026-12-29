import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const _followAlong = LaunchTarget.table(
  'Follow along',
  TableArgs(
    TablePreset.followAlong,
    system: CountingSystem.hiLo,
    deviations: true,
  ),
);

const atTheTableLesson = Lesson(
  id: 'at_the_table',
  number: 11,
  title: 'Putting it together',
  summary: 'Count, bet and play full hands, one step at a time.',
  minutes: 8,
  bestAfter: ['true_count', 'basic_strategy', 'bet_sizing', 'deviations'],
  lessonTable: true,
  outcome: 'You can run the whole routine: count, bet, play, count again.',
  links: [
    _followAlong,
    LaunchTarget.table(
      'Keep the count',
      TableArgs(
        TablePreset.count,
        system: CountingSystem.hiLo,
        deviations: true,
      ),
    ),
    LaunchTarget.table(
      'Size your bets',
      TableArgs(TablePreset.bet, system: CountingSystem.hiLo, deviations: true),
    ),
    LaunchTarget.table(
      'Full practice',
      TableArgs(TablePreset.full, system: CountingSystem.hiLo),
    ),
  ],
  steps: [
    RevealStep(
      'at_the_table.loop',
      'The routine',
      'Every round follows the same three steps. Tap them in order.',
      [
        RevealItem(
          front: 'Before the deal',
          back: 'Work out the true count, then bet.',
        ),
        RevealItem(front: 'During', back: 'Count every card. Play the hand.'),
        RevealItem(
          front: 'After',
          back: 'Count the hole card and the dealer\'s draws. Then repeat.',
        ),
      ],
      ordered: true,
    ),
    GuidedHandStep('at_the_table.hand_1', 'Hand one, fresh shoe', [
      DealBeat('Th 6s'),
      DealBeat('5d', toDealer: true),
      AskCountBeat(),
      AskActionBeat(),
      NoteBeat(
        'You stand on 16. The dealer turns over the hole card and draws.',
      ),
      DealBeat('Kc 8h', toDealer: true),
      AskCountBeat(),
      NoteBeat(
        'The dealer busts with 23. You won and the count is 0. Winning and the count are not linked.',
      ),
    ]),
    GuidedHandStep('at_the_table.hand_2', 'Hand two, same shoe', [
      DealBeat('5c 6d'),
      DealBeat('6h', toDealer: true),
      AskCountBeat(),
      AskActionBeat(),
      NoteBeat('You double: twice the bet, and exactly one more card.'),
      DealBeat('Ts'),
      AskCountBeat(),
      NoteBeat('You have 21. Now the dealer plays.'),
      DealBeat('4s 3d 9c', toDealer: true),
      AskCountBeat(),
      NoteBeat('The dealer busts with 22, and you win the doubled bet.'),
    ]),
    BetStep(
      'at_the_table.next_bet',
      'Bet for hand three',
      running: 4,
      decksLeft: 6,
      note: 'Only 12 cards have been played, so there are still about 6 decks. +4 ÷ 6 is less than 1, so the true count is 0. That is 1 unit.',
    ),
    BetStep(
      'at_the_table.later',
      'Later in the shoe',
      running: 10,
      decksLeft: 2.5,
      note: '3.5 decks are in the tray, so 2.5 are left. +10 ÷ 2.5 = +4. That is 6 units.',
    ),
    GuidedHandStep(
      'at_the_table.hand_3',
      'Hand three, big bet',
      [
        DealBeat('9s 7d'),
        DealBeat('Td', toDealer: true),
        AskCountBeat(),
        NoteBeat(
          'Cards have come out since you bet. Work out the true count again and play with the count now, not the one you bet on.',
        ),
        AskActionBeat(),
        NoteBeat(
          'The running count is +9. +9 ÷ 2.5 is 3.6, so the true count is +3.\n\nBasic strategy hits 16 against 10. But this hand has an index of 0: at a true count of 0 or higher, the count changes the play to stand.',
        ),
        DealBeat('Qh', toDealer: true),
        AskCountBeat(),
        NoteBeat(
          'The dealer has 20 and you lose 6 units. The right bet and the right play still lost. That is normal. Judge your decisions, not one result.',
        ),
      ],
      start: 10,
      decksLeft: 2.5,
      betUnits: 6,
    ),
    ChoiceStep(
      'at_the_table.shuffle',
      'The shoe ends',
      'The cut card comes out. The dealer finishes the round and shuffles. The running count was +8. What is it now?',
      ['0', '+4', '+8'],
      0,
      'A shuffle puts every card back, so the count starts again at 0.',
      shuffle: false,
    ),
    ExplainStep(
      'at_the_table.penetration',
      'How deep they deal',
      'The deeper the dealer deals, the more useful the count. At 75% in a 6 deck shoe, 4.5 decks are dealt.\n\nBelow about two thirds, counting is worth much less.',
      terms: ['penetration', 'cut_card'],
    ),
    RevealStep(
      'at_the_table.ladder',
      'Four practice stages',
      'The practice table grows with you. Tap each stage.',
      [
        RevealItem(
          front: 'Follow along',
          back: 'The count stays on screen. The coach speaks up after a wrong play. Opened from this lesson, that includes the plays that change with the count. Tap Hint for help before you act.',
        ),
        RevealItem(
          front: 'Keep the count',
          back: 'The count is hidden. You are asked for it every few rounds.',
        ),
        RevealItem(
          front: 'Size your bets',
          back: 'You choose each bet, then see what the ramp says.',
        ),
        RevealItem(
          front: 'Full practice',
          back: 'No help until the end of the shoe, only a count check every few rounds.',
        ),
      ],
      ordered: true,
    ),
    LaunchStep(
      'at_the_table.go_table',
      'Take a seat',
      'Start with the count on screen and a coach beside you.',
      _followAlong,
    ),
  ],
  quiz: [
    QuizItem(
      ChoiceStep(
        'at_the_table.q1',
        'One round, in order',
        'What is the order of a round?',
        [
          'Count, bet, play, count again',
          'Play, bet, count',
          'Bet, shuffle, count',
        ],
        0,
        'The count sets the bet, and the new cards change the count for the next one.',
      ),
      review: 'at_the_table.loop',
    ),
    QuizItem(
      BetStep(
        'at_the_table.q2',
        'How many units?',
        running: 6,
        decksLeft: 3,
        note: '+6 ÷ 3 = +2. That is 2 units.',
      ),
      review: 'at_the_table.later',
    ),
    QuizItem(
      CountStep(
        'at_the_table.q3',
        'Carry on from +2',
        ['3c Jh', 'Ac'],
        start: 2,
        labels: ['You', 'Dealer'],
        note: 'The 3 and the jack cancel. The ace takes +2 down to +1.',
      ),
      review: 'at_the_table.hand_1',
    ),
    QuizItem(
      ChoiceStep(
        'at_the_table.q4',
        'The hole card',
        'When do you count the hole card?',
        ['When it is turned over', 'At the deal', 'Never'],
        0,
        'You can only count cards you have seen, and each card counts once.',
      ),
      review: 'at_the_table.loop',
    ),
    QuizItem(
      ChoiceStep(
        'at_the_table.q5',
        'Right play, lost hand',
        'You made the right play and lost the hand. What now?',
        [
          'Carry on the same way',
          'Change your strategy',
          'Double the next bet',
        ],
        0,
        'Good decisions lose often in the short run. One result tells you nothing.',
      ),
      review: 'at_the_table.hand_3',
    ),
  ],
);

import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';

const blackjackBasicsLesson = Lesson(
  id: 'blackjack_basics',
  number: 2,
  title: 'Blackjack basics',
  summary: 'Hand totals, your choices and the dealer\'s fixed rules.',
  minutes: 6,
  outcome: 'You can add up any hand and follow a full round of blackjack.',
  links: [LaunchTarget.table('Play a few hands', TablePreset.playOnly)],
  steps: [
    ExplainStep(
      'blackjack_basics.goal',
      'Beat the dealer',
      'The aim is to beat the dealer, not to reach 21.\n\nYou win if your total is higher without passing 21, or if the dealer goes over 21. Going over is called a bust.',
    ),
    RevealStep(
      'blackjack_basics.values',
      'What each card is worth',
      'Suits do not matter. Tap each card to see its worth.',
      [
        RevealItem(
          cards: '7d',
          front: 'Number card',
          back: 'Number cards are worth their number. This is 7.',
        ),
        RevealItem(
          cards: 'Kc',
          front: 'Picture card',
          back: 'J, Q and K are each worth 10.',
        ),
        RevealItem(
          cards: 'As',
          front: 'Ace',
          back: 'An ace is worth 1 or 11, whichever suits the hand.',
        ),
      ],
    ),
    ChoiceStep(
      'blackjack_basics.total_a',
      'Add it up',
      'What is this hand worth?',
      ['15', '16', '26'],
      1,
      'A king is worth 10, and 10 + 6 = 16.',
      cards: 'Kh 6c',
      shuffle: false,
    ),
    ExplainStep(
      'blackjack_basics.soft',
      'Soft hands',
      'An ace counted as 11 makes a soft hand. This is soft 17.\n\nOne more card cannot bust it, because the ace can drop to 1.',
      exhibit: CardsExhibit('As 6d'),
      terms: ['soft_hand', 'hard_hand'],
    ),
    ChoiceStep(
      'blackjack_basics.soft_draw',
      'The ace drops',
      'Soft 17 draws a 9. What is the hand worth now?',
      ['Hard 16', '26', 'It is bust'],
      0,
      'The ace drops from 11 to 1: 1 + 6 + 9 = 16.',
      cards: 'As 6d 9c',
      wrongNotes: {
        1: 'With the ace as 11 that is 26, which is over 21. So the ace counts as 1.',
        2: 'Count the ace as 1 before you call it a bust.',
      },
    ),
    ExplainStep(
      'blackjack_basics.blackjack',
      'Blackjack',
      'An ace with a ten-value card on the first two cards is a blackjack.\n\nAt 3:2, a 10 chip bet wins 15. At a 6:5 table it wins only 12, so look for 3:2.',
      exhibit: CardsExhibit('Ah Js'),
      terms: ['natural', 'push'],
      note: 'If you and the dealer both have blackjack, it is a push: your bet comes back.',
    ),
    RevealStep(
      'blackjack_basics.actions',
      'Your choices',
      'On your turn you choose what to do. Tap each choice.',
      [
        RevealItem(front: 'Hit', back: 'Take a card.'),
        RevealItem(front: 'Stand', back: 'Stop and keep your total.'),
        RevealItem(
          front: 'Double',
          back: 'Double the bet and take exactly one card.',
        ),
        RevealItem(
          front: 'Split',
          back: 'Two cards of equal value become two hands, with a second bet.',
        ),
        RevealItem(
          front: 'Surrender',
          back: 'At some tables, give up the hand and lose half the bet.',
        ),
        RevealItem(
          front: 'Insurance',
          back: 'A side bet offered when the dealer shows an ace.',
        ),
      ],
    ),
    ExplainStep(
      'blackjack_basics.dealer_rules',
      'The dealer has no choices',
      'The dealer draws to 16 and stops at 17.\n\nS17 means the dealer stands on soft 17. H17 means the dealer hits it, which is worse for you.',
      terms: ['s17', 'h17', 'upcard', 'hole_card'],
    ),
    ChoiceStep(
      'blackjack_basics.dealer_play',
      'Who wins?',
      'The dealer showed a 6, turned over a ten, then drew a 5. You have 20. Who wins?',
      ['The dealer, with 21', 'You, with 20', 'Nobody, it is a push'],
      0,
      '6 + 10 is 16, so the dealer had to draw. The 5 makes 21, which beats 20.',
      dealer: '6s Td 5h',
    ),
    ChoiceStep(
      'blackjack_basics.bust_order',
      'Who goes first matters',
      'You bust, then the dealer busts. What is the result?',
      ['You lose', 'Push', 'The hand is replayed'],
      0,
      'You act first, and your bet is lost as soon as you bust. This is where most of the house edge comes from.',
    ),
  ],
  quiz: [
    QuizItem(
      ChoiceStep(
        'blackjack_basics.q1',
        'An ace and a 7',
        'What is this hand worth?',
        ['Soft 18', '8 only', 'Hard 18'],
        0,
        'The ace counts as 11: 11 + 7 = 18. An ace counted as 11 makes it soft.',
        cards: 'Ad 7s',
      ),
      review: 'blackjack_basics.soft',
    ),
    QuizItem(
      ChoiceStep(
        'blackjack_basics.q2',
        'One more card',
        'What is this hand worth?',
        ['Hard 16', '26', 'Soft 16'],
        0,
        '11 would take the hand to 26, so the ace is 1: 1 + 7 + 8 = 16. With the ace as 1, the hand is hard.',
        cards: 'Ad 7s 8c',
      ),
      review: 'blackjack_basics.soft_draw',
    ),
    QuizItem(
      ChoiceStep(
        'blackjack_basics.q3',
        'A blackjack pays',
        'You bet 10 chips and get a blackjack at a 3:2 table. How many chips do you win?',
        ['10', '12', '15', '20'],
        2,
        '3:2 pays one and a half times the bet: 10 x 1.5 = 15. At 6:5 it would be 12.',
        shuffle: false,
      ),
      review: 'blackjack_basics.blackjack',
    ),
    QuizItem(
      ChoiceStep(
        'blackjack_basics.q4',
        'The dealer\'s turn',
        'The dealer has hard 16. The dealer must...',
        ['Draw', 'Stand', 'Choose'],
        0,
        'The dealer always draws on 16 or less, whatever you have.',
      ),
      review: 'blackjack_basics.dealer_rules',
    ),
    QuizItem(
      ChoiceStep(
        'blackjack_basics.q5',
        'Who wins?',
        'The dealer finishes with 20. What happens to your hand?',
        ['You win', 'Push', 'You lose'],
        0,
        '9 + 9 + 3 = 21, which beats 20.',
        cards: '9c 9h 3d',
      ),
      review: 'blackjack_basics.goal',
    ),
  ],
);

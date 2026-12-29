import 'package:ace_count/core/bet_advice.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/tutorial/lesson_model.dart';
import 'package:ace_count/features/learn/player/quiz_results.dart';
import 'package:ace_count/features/learn/player/step_view.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Plays lessons through the same controls a learner uses.
class LessonDriver {
  LessonDriver(this.tester);
  final WidgetTester tester;

  bool get atResults => find.byType(QuizResults).evaluate().isNotEmpty;
  LessonStep get step => tester.widget<StepView>(find.byType(StepView)).step;

  Future<void> tap(Finder finder) async {
    await tester.pump(settleTime); // new buttons ignore taps at first
    // Centred, so that tall targets on short screens are hit in view.
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> tapText(String text) => tap(find.text(text));

  /// The one filled button that moves the step along.
  Finder get primary => find.descendant(
    of: find.byType(StepScaffold),
    matching: find.byWidgetPredicate(
      (w) =>
          w is FilledButton &&
          w.child is Text &&
          !PlayerAction.values.any((a) => a.label == (w.child! as Text).data),
    ),
  );

  Future<void> next() => tap(primary);

  String get primaryLabel =>
      (tester.widget<FilledButton>(primary).child! as Text).data!;

  bool get canGoOn => tester.widget<FilledButton>(primary).onPressed != null;

  Future<void> setRail(int target) async {
    AnswerRail rail() => tester.widget<AnswerRail>(find.byType(AnswerRail));
    final label = rail().label;
    Future<void> move(String way) => tap(find.byTooltip('$label, one $way'));
    if (!rail().answered) {
      expect(canGoOn, isFalse, reason: 'Check before an answer is set');
      if (rail().value == target) await move('more');
    }
    while (rail().value != target) {
      await move(rail().value < target ? 'more' : 'less');
    }
  }

  /// Answers the step on screen, then moves on. With [right] false, a quiz
  /// question is answered wrongly.
  Future<void> play({bool right = true}) async {
    final step = this.step;
    switch (step) {
      case ExplainStep() || LaunchStep():
        break;
      case RevealStep(:final items):
        final panels = find.byType(AcePanel);
        expect(canGoOn, isFalse);
        for (var i = 0; i < items.length; i++) {
          await tap(panels.at(i));
        }
      case ChoiceStep(:final options, :final correct):
        await tapText(
          options[right ? correct : (correct + 1) % options.length],
        );
      case TagStep(:final cards, :final system):
        for (final (i, card) in PlayingCard.parseAll(cards).indexed) {
          if (i > 0 && !right) await next();
          final tag = system.tag(card.rank);
          final value = right
              ? tag
              : system.distinctTags.firstWhere((t) => t != tag);
          await tap(
            find.descendant(
              of: find.byType(SignedChoiceBar),
              matching: find.text(signed(value)),
            ),
          );
        }
      case CountStep(:final together):
        if (!together) {
          while (find.byType(AnswerRail).evaluate().isEmpty) {
            await next();
          }
        }
        await setRail(countAnswer(step) + (right ? 0 : 1));
        await next();
      case CancelStep(:final cards):
        final all = PlayingCard.parseAll(cards);
        final low = [...all.where((c) => CountingSystem.hiLo.tag(c.rank) > 0)];
        final high = [...all.where((c) => CountingSystem.hiLo.tag(c.rank) < 0)];
        Finder view(PlayingCard card) => find.byWidgetPredicate(
          (w) => w is PlayingCardView && w.card == card,
        );
        while (low.isNotEmpty && high.isNotEmpty) {
          await tap(view(low.removeLast()));
          await tap(view(high.removeLast()));
        }
        await setRail(low.length - high.length + (right ? 0 : 1));
        await next();
      case TrayStep(:final totalDecks, :final decksInTray):
        final target = totalDecks - decksInTray + (right ? 0 : 0.5);
        DeckStepper stepper() =>
            tester.widget<DeckStepper>(find.byType(DeckStepper));
        expect(canGoOn, isFalse, reason: 'Check before an answer is set');
        if (stepper().decks == target) await tap(find.text('?'));
        while (stepper().decks != target) {
          final way = stepper().decks > target ? 'less' : 'more';
          await tap(find.byTooltip('Decks left, half a deck $way'));
        }
        await next();
      case TrueCountStep():
        await setRail(trueCountAnswer(step) + (right ? 0 : 1));
        await next();
      case DecisionStep(:final cases):
        for (final (i, c) in cases.indexed) {
          if (i > 0) await next();
          await act(decisionAnswer(c), right: right);
        }
      case InsuranceStep(:final trueCounts):
        for (final (i, tc) in trueCounts.indexed) {
          if (i > 0) await next();
          await tapText(
            insuranceAnswer(tc) == right ? 'Take insurance' : 'No insurance',
          );
        }
      case BetStep():
        final at = betRamp.indexOf(betAnswer(step));
        final units = betRamp[right ? at : (at + 1) % betRamp.length];
        await tapText(units == 1 ? '1 unit' : '$units units');
      case ChartStep(:final cells):
        for (final (i, cell) in cells.indexed) {
          if (i > 0) await next();
          tester.widget<StrategyGrid>(find.byType(StrategyGrid)).onTap!(
            cell.row,
            cell.up,
          );
          await tester.pump();
          expect(primaryLabel, 'Check');
          await next();
        }
      case GuidedHandStep():
        await _guidedHand(step);
      case GeneratedCountStep() || GeneratedTagStep():
        fail('Generated steps are resolved before they are shown');
    }
    expect(canGoOn, isTrue, reason: '${step.id} should be finished');
    await next();
  }

  Future<void> act(PlayerAction answer, {bool right = true}) => tapText(
    right
        ? answer.label
        : (answer == PlayerAction.hit ? PlayerAction.stand : PlayerAction.hit)
              .label,
  );

  Future<void> _guidedHand(GuidedHandStep step) async {
    final player = <String>[], dealer = <String>[];
    var count = step.start;
    for (final (i, beat) in step.beats.indexed) {
      switch (beat) {
        case DealBeat(:final cards, :final toDealer):
          (toDealer ? dealer : player).add(cards);
          for (final card in PlayingCard.parseAll(cards)) {
            count += CountingSystem.hiLo.tag(card.rank);
          }
        case AskCountBeat():
          await setRail(count);
          await next();
        case AskActionBeat():
          final decks = step.decksLeft;
          await act(
            decisionAnswer(
              DecisionCase(
                player.join(' '),
                dealer.join(' ').split(' ').first,
                trueCount: decks == null
                    ? null
                    : trueCount(
                        running: count,
                        cardsRemaining: cardsFromDecks(decks),
                      ),
              ),
            ),
          );
        case NoteBeat():
          break;
      }
      if (i < step.beats.length - 1) await next();
    }
  }

  /// Plays from here to the results. [wrong] picks the quiz questions to miss,
  /// counted from 0; the lesson steps are always answered right.
  Future<void> finish({Set<int> wrong = const {}, int steps = 0}) async {
    for (var i = 0; i < steps; i++) {
      await play();
    }
    for (var question = 0; !atResults; question++) {
      await play(right: !wrong.contains(question));
    }
  }
}

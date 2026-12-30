import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/features/drills/card_flash_drill.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

const _frame = Duration(milliseconds: 20);

void main() {
  late StateSetter update;
  var question = 0, wrong = 0;
  var leaving = false;

  Finder card(String label) => find.byWidgetPredicate(
    (w) => w is PlayingCardView && w.card?.label == label,
  );
  // From the middle of the 400 px wide screen.
  double at(WidgetTester tester, Finder f) => tester.getCenter(f).dx - 200;
  double seen(WidgetTester tester, Finder f) => tester
      .widgetList<Opacity>(find.ancestor(of: f, matching: find.byType(Opacity)))
      .fold(1, (all, o) => all * o.opacity);

  Future<void> pump(
    WidgetTester tester, {
    bool reduceMotion = false,
    AppSettings? settings,
  }) async {
    question = wrong = 0;
    leaving = false;
    final cards = PlayingCard.parseAll('5s Kd 5s');
    await pumpScreen(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, set) {
            update = set;
            return Center(
              child: CardSwap(
                question: question,
                wrong: wrong,
                leaving: leaving,
                child: PlayingCardView(card: cards[question], width: 100),
              ),
            );
          },
        ),
      ),
      size: const Size(400, 600),
      reduceMotion: reduceMotion,
      settings: settings,
    );
  }

  testWidgets('the next card slides in as the last one slides off', (
    tester,
  ) async {
    await pump(tester);
    final five = card('5♠'), king = card('K♦');
    expect(at(tester, five), 0);
    update(() => question++);
    await tester.pump();
    // In full view at once, so it can be read and answered straight away.
    expect(at(tester, king), greaterThan(40));
    expect(seen(tester, king), 1);
    await tester.pump(_frame * 3);
    expect(at(tester, five), lessThan(-10));
    expect(seen(tester, five), lessThan(1));
    // The next one may come before this is over.
    update(() => question++);
    await tester.pumpAndSettle();
    expect(king, findsNothing);
    expect(five, findsOneWidget);
    expect(at(tester, five), 0);
  });

  testWidgets('a leaving card can be read first and is gone in time', (
    tester,
  ) async {
    await pump(tester);
    final five = card('5♠'), king = card('K♦');
    update(() => leaving = true);
    await tester.pump();
    await tester.pump(Motion.advance * 0.55);
    expect(at(tester, five), 0);
    expect(seen(tester, five), 1);
    await tester.pump(Motion.advance * 0.45);
    expect(seen(tester, five), 0);
    update(() {
      leaving = false;
      question++;
    });
    await tester.pump();
    expect(five, findsNothing); // it does not slide off twice
    expect(seen(tester, king), 1);
    await tester.pumpAndSettle();
    expect(at(tester, king), 0);
  });

  testWidgets('a leaving card waits while the drill does', (tester) async {
    await pump(tester);
    final five = card('5♠');
    update(() => leaving = true);
    await tester.pump();
    await tester.pump(Motion.advance * 0.8);
    update(() => leaving = false);
    await tester.pump();
    final place = at(tester, five);
    expect(place, lessThan(0));
    await tester.pump(const Duration(seconds: 2));
    expect(at(tester, five), place);
    update(() => leaving = true);
    await tester.pump();
    await tester.pump(Motion.advance * 0.25);
    expect(seen(tester, five), 0);
  });

  testWidgets('a shake ends with its card', (tester) async {
    await pump(tester);
    update(() => wrong++);
    await tester.pump();
    await tester.pump(_frame);
    update(() => question++);
    await tester.pump();
    var last = at(tester, card('K♦'));
    expect(last, 72);
    while (last > 0.01) {
      await tester.pump(_frame);
      final now = at(tester, card('K♦'));
      expect(now, inInclusiveRange(0, last)); // straight in, no swing
      last = now;
    }
  });

  testWidgets('a wrong answer shakes the card, each time', (tester) async {
    await pump(tester);
    final five = card('5♠');
    for (var i = 0; i < 2; i++) {
      update(() => wrong++);
      await tester.pump();
      final xs = <double>[];
      for (var t = Duration.zero; t < Motion.shake; t += _frame) {
        await tester.pump(_frame);
        xs.add(at(tester, five));
      }
      expect(xs.reduce((a, b) => a > b ? a : b), greaterThan(2));
      expect(xs.reduce((a, b) => a < b ? a : b), lessThan(-2));
      await tester.pumpAndSettle();
      expect(at(tester, five), 0);
      expect(seen(tester, five), 1);
    }
  });

  for (final (name, system, settings) in [
    ('the phone', true, null),
    ('the settings', false, const AppSettings(reduceMotion: true)),
  ]) {
    testWidgets('the card stays still when $name asks for less motion', (
      tester,
    ) async {
      await pump(tester, reduceMotion: system, settings: settings);
      Future<void> still(String label) async {
        for (var i = 0; i < 30; i++) {
          await tester.pump(_frame);
          expect(find.byType(PlayingCardView), findsOneWidget);
          expect(at(tester, card(label)), 0);
          expect(seen(tester, card(label)), 1);
        }
      }

      update(() => wrong++);
      await still('5♠');
      update(() => leaving = true);
      await still('5♠');
      update(() {
        leaving = false;
        question++;
      });
      await still('K♦');
    });
  }

  group('in the card drill', () {
    DrillResult? result;
    Future<void> start(
      WidgetTester tester,
      int level, {
      bool selfPaced = false,
      bool reduceMotion = false,
    }) {
      result = null;
      return pumpScreen(
        tester,
        CardFlashDrill(
          run: DrillRun(
            id: DrillId.cardFlash,
            level: drillLevels[DrillId.cardFlash]![level - 1],
            system: CountingSystem.hiLo,
            variant: '${CountingSystem.hiLo.name}${selfPaced ? '-self' : ''}',
          ),
          onFinished: (r, _) => result = r,
        ),
        reduceMotion: reduceMotion,
        size: const Size(400, 800),
        now: tester.binding.clock.now,
      );
    }

    int right(WidgetTester tester) => tester
        .widgetList<PlayingCardView>(find.byType(PlayingCardView))
        .fold(0, (sum, v) => sum + CountingSystem.hiLo.tag(v.card!.rank));
    void choose(WidgetTester tester, int value) => tester
        .widget<SignedChoiceBar>(find.byType(SignedChoiceBar))
        .onChosen!(value);

    testWidgets('moving cards take no time from the run', (tester) async {
      await start(tester, 2);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 1));
        choose(tester, right(tester));
        await tester.pump();
        await tester.pump(Motion.advance);
      }
      expect(result!.correct, 40);
      expect(result!.median, const Duration(seconds: 1));
      expect(result!.elapsed, const Duration(seconds: 60));
    });

    for (final reduceMotion in [false, true]) {
      testWidgets(
        'the value pops onto the card, reduced motion: $reduceMotion',
        (tester) async {
          await start(tester, 1, selfPaced: true, reduceMotion: reduceMotion);
          choose(tester, right(tester));
          await tester.pump();
          await tester.pump(_frame);
          double size() => tester
              .renderObject<RenderBox>(find.byType(TagPill))
              .getTransformTo(tester.renderObject(find.byType(CardSwap)))
              .entry(0, 0);
          final early = size();
          await tester.pumpAndSettle();
          expect(early, reduceMotion ? size() : lessThan(size() * 0.95));
        },
      );
    }

    testWidgets('at your own pace a right card stays until Next', (
      tester,
    ) async {
      await start(tester, 1, selfPaced: true);
      choose(tester, right(tester));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      final shown = find.byType(PlayingCardView);
      expect(at(tester, shown), 0);
      expect(seen(tester, shown), 1);
      expect(find.byType(FeedbackPanel), findsOneWidget);
    });

    testWidgets('the leave question holds the card where it is', (
      tester,
    ) async {
      await start(tester, 2);
      choose(tester, right(tester));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      final shown = find.byType(PlayingCardView);
      expect(find.text('Keep going'), findsOneWidget);
      expect(at(tester, shown), 0);
      expect(seen(tester, shown), 1);
      await tester.tap(find.text('Keep going'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 40'), findsOneWidget);
      expect(at(tester, shown), 0);
      expect(seen(tester, shown), 1);
    });

    testWidgets('a right card leaves, a wrong one shakes and stays', (
      tester,
    ) async {
      await start(tester, 2);
      final shown = find.byType(PlayingCardView);
      choose(tester, right(tester));
      await tester.pump();
      await tester.pump(Motion.advance * 0.9);
      expect(at(tester, shown), lessThan(-20));
      await tester.pump(Motion.advance * 0.1);
      await tester.pumpAndSettle();
      expect(at(tester, shown), 0);

      final value = right(tester);
      choose(tester, value == 0 ? 1 : 0);
      await tester.pump();
      await tester.pump(_frame * 2);
      expect(at(tester, shown), isNot(closeTo(0, 1)));
      await tester.pump(const Duration(seconds: 2));
      expect(at(tester, shown), 0);
      expect(seen(tester, shown), 1);
      expect(find.byType(FeedbackPanel), findsOneWidget);
    });
  });
}

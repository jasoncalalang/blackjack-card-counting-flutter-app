import 'package:flutter/services.dart';
import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

const _rules = GameRules(hitSoft17: true, lateSurrender: true);

Widget _step({VoidCallback? onNext, bool exhibit = true}) => StepScaffold(
  title: 'Decks left and the true count',
  onClose: () {},
  progressText: '12 of 20',
  progress: 0.6,
  trailing: const Text('5 in a row'),
  exhibit: exhibit
      ? CardFan(
          cards: PlayingCard.parseAll('9h 2d 5c'),
          width: 120,
          semanticLabel: 'Three cards',
        )
      : null,
  body: Text('Add each card as it lands. ' * 12),
  bottom: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s,
    children: [
      FilledButton(onPressed: onNext ?? () {}, child: const Text('Continue')),
      const FeedbackPanel(correct: true, message: 'Low cards count +1.'),
      ActionPad(enabled: PlayerAction.values.toSet(), onAction: (_) {}),
    ],
  ),
);

Widget _gallery() => DestinationScaffold(
  title: 'Practice',
  body: SingleChildScrollView(
    child: ContentWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.l,
        children: [
          const SectionTitle('Section'),
          AcePanel(
            onTap: () {},
            child: const LabelValue('Decision accuracy', '92% of 1,240 plays'),
          ),
          const NoticeBar(
            message: AppText.practiceOnly,
            actionLabel: 'About the law',
          ),
          const EmptyState(message: 'No results yet.', actionLabel: 'Try one'),
          const CountReadout(value: -14, label: 'Running count'),
          const CountRail(value: -14, label: 'Running count', start: -20),
          AnswerRail(value: 3, onChanged: (_) {}, label: 'Answer'),
          DeckStepper(decks: 3.5, max: 6, onChanged: (_) {}),
          const DeckTray(totalDecks: 8, decksInTray: 3),
          SignedChoiceBar(
            values: const [-2, -1, 0, 1, 2],
            captions: const {-2: '10 to king', 1: '2, 3 and 7'},
            onChosen: (_) {},
          ),
          const OptionList(
            options: ['Low cards', 'High cards, which help the player'],
            onChosen: null,
            chosen: 0,
            correct: 1,
          ),
          CardStrip(
            cards: PlayingCard.parseAll('9h 2d 5c Ks As 3d'),
            captions: const ['0', '+1', '+2', '+1', '0', '+1'],
          ),
          const ResultSummary(
            score: '18 of 20',
            message: 'Two aces slipped by.',
            comparison: 'Best before: 85%',
            newBest: true,
            child: ChipAmount(124000),
          ),
          const Sparkline(
            values: [0.5, 0.7, 0.9],
            endLabel: '90%',
            semanticLabel: 'Accuracy over 3 sessions, from 50% to 90%',
          ),
          const BarList(
            bars: [
              (label: 'True 0', value: -0.5, text: '\u22120.5%'),
              (label: 'True +3', value: 1, text: '+1%'),
            ],
          ),
          for (final t in ChartTable.values)
            StrategyGrid(table: t, rules: _rules, onTap: (_, _) {}),
          const StrategyLegend(rules: _rules),
        ],
      ),
    ),
  ),
);

void main() {
  testLayouts('step', _step);
  testLayouts('step without exhibit', () => _step(exhibit: false));
  testLayouts('gallery', _gallery);

  testWidgets('step: primary action works on the smallest screen', (
    tester,
  ) async {
    var taps = 0;
    await pumpScreen(
      tester,
      _step(onNext: () => taps++),
      size: const Size(320, 568),
      textScale: 2,
    );
    await tester.tap(find.text('Continue'));
    expect(taps, 1);
  });

  testWidgets('step: an arrow shows while more is below', (tester) async {
    Widget screen(Object question, {int lines = 40}) => StepScaffold(
      title: 'Lesson',
      onClose: () {},
      question: question,
      body: Text('One line.\n' * lines),
      bottom: const Text('Answer here'),
    );
    await pumpScreen(tester, screen(1));
    final cue = find.byKey(scrollCueKey);
    final offset = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(cue, findsOneWidget);
    while (cue.evaluate().isNotEmpty) {
      final before = offset.pixels;
      await tester.tap(cue);
      await tester.pump();
      await tester.pump();
      expect(offset.pixels, greaterThan(before));
    }
    expect(offset.extentAfter, lessThan(40));

    await pumpScreen(tester, screen(1, lines: 2));
    expect(cue, findsNothing);
  });

  testWidgets('step: the next question starts at its top', (tester) async {
    final question = ValueNotifier(1);
    addTearDown(question.dispose);
    await pumpScreen(
      tester,
      ValueListenableBuilder(
        valueListenable: question,
        builder: (_, value, _) => StepScaffold(
          title: 'Lesson',
          onClose: () {},
          question: value,
          body: Text('One line.\n' * 40),
          bottom: const Text('Answer here'),
        ),
      ),
    );
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -200),
    );
    await tester.pump();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.pixels, greaterThan(0));
    question.value = 2;
    await tester.pump();
    await tester.pump();
    expect(position.pixels, 0);
  });

  testWidgets('step: progress is spoken once', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final (text, spoken) in [
      ('2 of 9', 'Step 2 of 9'),
      ('Quiz, 1 of 5', 'Quiz, 1 of 5'),
    ]) {
      await pumpScreen(
        tester,
        StepScaffold(
          title: 'Lesson',
          onClose: () {},
          progressText: text,
          progress: 0.2,
          body: const Text('Body'),
          bottom: const Text('Bottom'),
        ),
      );
      expect(
        tester.getSemantics(find.byType(LinearProgressIndicator)).label,
        contains(spoken),
      );
      expect(find.bySemanticsLabel(RegExp('Step Quiz')), findsNothing);
    }
    semantics.dispose();
  });

  testWidgets('step: footer stays in reach under long content', (tester) async {
    for (final (size, scale) in const [
      (Size(320, 568), 2.0),
      (Size(390, 844), 1.0),
      (Size(844, 390), 1.0),
      (Size(568, 320), 2.0), // too short to pin, so it scrolls
    ]) {
      var taps = 0;
      await pumpScreen(
        tester,
        StepScaffold(
          title: 'Lesson',
          onClose: () {},
          exhibit: const SizedBox(height: 40),
          body: const Text('Body'),
          bottom: Text('A long explanation. ' * 60),
          footer: FilledButton(
            onPressed: () => taps++,
            child: const Text('Continue to the next question'),
          ),
        ),
        size: size,
        textScale: scale,
      );
      final button = find.byType(FilledButton);
      if (size.height > 320) {
        expect(tester.getRect(button).bottom, lessThanOrEqualTo(size.height));
      } else {
        await tester.ensureVisible(button);
        await tester.pump();
      }
      await tester.tap(button);
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('step: exhibit moves left when wide, says its progress', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    double gap() =>
        tester.getTopLeft(find.text('Continue')).dx -
        tester.getTopRight(find.byType(CardFan)).dx;
    await pumpScreen(tester, _step());
    expect(gap(), isNegative);
    expect(find.bySemanticsLabel('Step 12 of 20'), findsOne);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await pumpScreen(tester, _step(), size: const Size(844, 390));
    expect(gap(), isPositive);
    await pumpScreen(tester, _step(), size: const Size(820, 1180));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('content width limits and fills', (tester) async {
    for (final (screen, width) in [
      (320.0, 296.0),
      (390.0, 358.0),
      (1180.0, 720.0),
    ]) {
      await pumpScreen(
        tester,
        const Scaffold(
          body: ContentWidth(child: SizedBox(key: Key('c'), height: 10)),
        ),
        size: Size(screen, 800),
      );
      expect(tester.getSize(find.byKey(const Key('c'))).width, width);
    }
  });

  testWidgets('settings gear opens settings', (tester) async {
    await pumpScreen(
      tester,
      const DestinationScaffold(title: 'Learn', body: SizedBox()),
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('route:'), findsOne);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(568, 320), 2.0),
    (const Size(820, 1180), 1.0),
  ]) {
    testWidgets('sheet and confirm at ${size.width.toInt()}', (tester) async {
      late BuildContext context;
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
        size: size,
        textScale: scale,
      );
      final picked = showAceSheet<int>(
        context,
        title: 'What is the running count after this hand?',
        builder: (_) => Text('Some words. ' * 60),
        actions: (context) => [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(7),
            child: const Text('Submit'),
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pump(settleTime);
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(await picked, 7);

      for (final (press, want) in [
        ('End drill', true),
        ('Keep going', false),
      ]) {
        final answer = confirm(
          context,
          title: 'End this drill?',
          message: 'Your 14 answers will still count.',
          yes: 'End drill',
          no: 'Keep going',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(press));
        await tester.pumpAndSettle();
        expect(await answer, want);
      }
      final dismissed = confirm(context, title: 'T', message: 'M', yes: 'Y');
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(await dismissed, isFalse);
    });
  }

  testWidgets('something taller than the page is shown from its start', (
    tester,
  ) async {
    late StateSetter change;
    var open = false;
    await pumpScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Column(
                children: [
                  const SizedBox(height: 500),
                  if (open)
                    const Reveal(
                      child: SizedBox(height: 1500, child: Text('start')),
                    ),
                  const SizedBox(height: 900),
                ],
              );
            },
          ),
        ),
      ),
      reduceMotion: false,
    );
    change(() => open = true);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Reveal)).dy, 0);
  });

  testWidgets('step: the arrow is large enough to hit', (tester) async {
    await pumpScreen(
      tester,
      const Scaffold(
        body: CuedScroll.wide(child: SizedBox(height: 3000, width: 300)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(scrollCueKey)), const Size(48, 48));
    await tester.tapAt(
      tester.getTopLeft(find.byKey(scrollCueKey)) + const Offset(2, 2),
    );
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(0),
    );
  });

  testWidgets('a result takes the screen reader focus', (tester) async {
    final semantics = tester.ensureSemantics();
    final events = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async => events.add((message as Map?)?['type']),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await pumpScreen(
      tester,
      const Scaffold(
        body: ResultSummary(score: '9 of 10', message: 'A best.'),
      ),
    );
    expect(events, contains('focus'));
    expect(find.bySemanticsLabel('9 of 10. A best.'), findsOneWidget);
    semantics.dispose();
  });
}

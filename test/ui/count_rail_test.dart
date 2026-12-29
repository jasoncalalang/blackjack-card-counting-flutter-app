import 'package:ace_count/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

Widget _page(Widget child) => Scaffold(
  body: Center(
    child: Padding(padding: const EdgeInsets.all(12), child: child),
  ),
);

class _Answer extends StatefulWidget {
  const _Answer({this.start = 0});
  final int start;
  @override
  State<_Answer> createState() => _AnswerState();
}

class _AnswerState extends State<_Answer> {
  late int value = widget.start;
  @override
  Widget build(BuildContext context) => _page(
    AnswerRail(
      value: value,
      label: 'Running count',
      onChanged: (v) => setState(() => value = v),
    ),
  );
}

void main() {
  int value(WidgetTester tester) =>
      tester.state<_AnswerState>(find.byType(_Answer)).value;

  testWidgets('rail says its value', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, _page(const CountRail(value: -4, label: 'Count')));
    expect(find.text('\u22124'), findsOne);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Count')),
      isSemantics(label: 'Count', value: 'minus 4'),
    );
    handle.dispose();
  });

  testWidgets('a hidden rail is the same whatever the count', (tester) async {
    final handle = tester.ensureSemantics();
    final beads = <Rect>{};
    for (final v in [0, 7, -33]) {
      await pumpScreen(
        tester,
        _page(CountRail(value: v, label: 'Count', hidden: true, start: -20)),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('Count, hidden'));
      expect(node.value, isEmpty);
      expect(find.byType(Text), findsNothing);
      beads.add(tester.getRect(find.byIcon(Icons.visibility_off_outlined)));
    }
    expect(beads, hasLength(1));
    await pumpScreen(
      tester,
      _page(const CountReadout(value: 7, label: 'Count', hidden: true)),
    );
    expect(find.text('+7'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Count, hidden')).value,
      isEmpty,
    );
    handle.dispose();
  });

  testWidgets('rail copes with KO starts and large counts', (tester) async {
    for (final v in [-28, 4, 95, -200]) {
      await pumpScreen(
        tester,
        _page(CountRail(value: v, label: 'Count', start: -28)),
        size: const Size(320, 568),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('+4'), v == 4 ? findsNWidgets(2) : findsOne);
    }
  });

  testWidgets('answer by buttons, tap, drag and arrows', (tester) async {
    await pumpScreen(tester, const _Answer());
    await tester.tap(find.byTooltip('Running count, one more'));
    await tester.pump();
    expect(value(tester), 1);
    await tester.tap(find.byTooltip('Running count, one less'));
    await tester.pump();
    expect(value(tester), 0);

    final minus = tester.getRect(find.byTooltip('Running count, one less'));
    final plus = tester.getRect(find.byTooltip('Running count, one more'));
    await tester.tapAt(Offset(plus.left - 6, plus.center.dy));
    await tester.pump();
    expect(value(tester), 20);
    await tester.tap(find.byTooltip('Running count, one more'));
    expect(value(tester), 20);

    await tester.dragFrom(
      Offset(plus.left - 30, plus.center.dy),
      Offset(minus.right - plus.left, 0),
    );
    await tester.pump();
    expect(value(tester), -20);

    // Focus: minus is disabled at the end, so the rail comes first.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(value(tester), -18);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(value(tester), -19);
  });

  testWidgets('answer rail is a slider; locked it does nothing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const _Answer(start: 2));
    final rail = find.bySemanticsLabel('Running count');
    expect(
      tester.getSemantics(rail),
      isSemantics(
        isSlider: true,
        value: 'plus 2',
        increasedValue: 'plus 3',
        decreasedValue: 'plus 1',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    await pumpScreen(
      tester,
      _page(
        const AnswerRail(value: 2, onChanged: null, label: 'Running count'),
      ),
    );
    expect(
      tester.getSemantics(rail),
      isSemantics(isSlider: true, hasIncreaseAction: false, value: 'plus 2'),
    );
    await tester.tapAt(tester.getCenter(find.byType(AnswerRail)));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('deck stepper moves by halves and stays in range', (
    tester,
  ) async {
    final got = <double>[];
    Future<void> at(double decks) => pumpScreen(
      tester,
      _page(DeckStepper(decks: decks, max: 6, onChanged: got.add)),
    );
    final less = find.byTooltip('Decks left, half a deck less');
    final more = find.byTooltip('Decks left, half a deck more');
    await at(3.5);
    await tester.tap(less);
    await tester.tap(more);
    await at(3.3);
    await tester.tap(less);
    await tester.tap(more);
    await at(6);
    await tester.tap(more);
    await at(0.5);
    await tester.tap(less);
    expect(got, [3, 4, 3, 3.5]);
  });

  testWidgets('the deck buttons stay under the finger', (tester) async {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(360, 740), 1.3),
      (Size(390, 844), 2.0),
    ]) {
      double? decks;
      await pumpScreen(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(
              builder: (context, setState) => DeckStepper(
                decks: decks ?? 3,
                answered: decks != null,
                max: 6,
                onChanged: (v) => setState(() => decks = v),
              ),
            ),
          ),
        ),
        size: size,
        textScale: scale,
      );
      final more = find.byTooltip('Decks left, half a deck more');
      final at = tester.getCenter(more);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
        await tester.pump();
      }
      expect(decks, 4.5, reason: '$size');
      expect(tester.getCenter(more), at);
      expect(
        find.textContaining('Set your answer').hitTestable(),
        findsNothing,
      );
    }
  });

  testWidgets('tray says the decks in words', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (decks, words) in [
      (0.0, 'no cards'),
      (0.5, 'half a deck'),
      (1.0, '1 deck'),
      (1.5, '1 and a half decks'),
      (2.52, '2 and a half decks'),
      (4.0, '4 decks'),
    ]) {
      expect(DeckTray.spokenDecks(decks), words);
    }
    await pumpScreen(
      tester,
      _page(const DeckTray(totalDecks: 6, decksInTray: 2.5)),
    );
    expect(
      find.bySemanticsLabel(
        'Discard tray for 6 decks, about 2 and a half decks in the tray',
      ),
      findsOne,
    );
    handle.dispose();
  });
}

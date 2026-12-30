import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

Widget _page(Widget child) => Scaffold(
  body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child),
);

void main() {
  testWidgets('choices ascend, say their sign, and answer', (tester) async {
    final handle = tester.ensureSemantics();
    final got = <int>[];
    await pumpScreen(
      tester,
      _page(
        SignedChoiceBar(
          values: const [1, 0, -1],
          captions: const {1: '2 to 6'},
          onChosen: got.add,
        ),
      ),
    );
    final x = [
      for (final t in ['\u22121', '0', '+1']) tester.getCenter(find.text(t)).dx,
    ];
    expect(x, [...x]..sort());
    expect(find.bySemanticsLabel(RegExp(r'plus 1\s+2 to 6')), findsOne);
    await tester.tap(find.text('\u22121'));
    expect(got, [-1]);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  group('choosing a value', () {
    final plus = find.widgetWithText(FilledButton, '+1');

    // How wide the number is drawn, 1 at rest. Includes the dip of the button.
    double size(WidgetTester tester) => tester
        .renderObject<RenderBox>(find.text('+1'))
        .getTransformTo(tester.renderObject(find.byType(SignedChoiceBar)))
        .entry(0, 0);

    Future<void> pump(
      WidgetTester tester,
      ValueChanged<int>? onChosen, {
      bool reduceMotion = false,
      AppSettings? settings,
    }) => pumpScreen(
      tester,
      _page(SignedChoiceBar(values: const [-1, 0, 1], onChosen: onChosen)),
      reduceMotion: reduceMotion,
      settings: settings,
    );

    testWidgets('the button dips under the finger and comes back', (
      tester,
    ) async {
      final got = <int>[];
      await pump(tester, got.add);
      final box = tester.getRect(find.byType(SignedChoiceBar));
      final finger = await tester.startGesture(tester.getCenter(plus));
      await tester.pump(const Duration(milliseconds: 150)); // it is a press
      await tester.pump(const Duration(milliseconds: 150));
      expect(size(tester), closeTo(0.95, 0.001));
      expect(tester.getRect(find.byType(SignedChoiceBar)), box);
      await finger.moveBy(const Offset(0, 200)); // not a tap after all
      await finger.up();
      await tester.pumpAndSettle();
      expect(size(tester), 1);
      expect(got, isEmpty);
    });

    testWidgets('the answer is given at once and the number bounces', (
      tester,
    ) async {
      final got = <int>[];
      await pump(tester, got.add);
      await tester.tap(plus);
      expect(got, [1]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(size(tester), greaterThan(1.15));
      // A second tap in the middle of it counts and starts it again.
      await tester.tap(plus);
      expect(got, [1, 1]);
      await tester.pumpAndSettle();
      expect(size(tester), 1);
    });

    testWidgets('a quick second tap at the very edge counts', (tester) async {
      final got = <int>[];
      await pump(tester, got.add);
      final edge = tester.getRect(plus).centerLeft + const Offset(0.5, 0);
      final finger = await tester.startGesture(edge);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 150));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 10));
      expect(size(tester), lessThan(1)); // still smaller than its place
      await tester.tapAt(edge);
      expect(got, [1, 1]);
      await tester.pumpAndSettle();
    });

    testWidgets('a ring spreads from the button and is gone after', (
      tester,
    ) async {
      final got = <int>[];
      await pump(tester, got.add);
      final ring = find
          .ancestor(
            of: plus,
            matching: find.byWidgetPredicate(
              (w) => w is CustomPaint && w.foregroundPainter != null,
            ),
          )
          .first;
      final drawn = paints
        ..something(
          (method, args) =>
              method == #drawRRect && (args[1] as Paint).strokeWidth == 3,
        );
      expect(ring, isNot(drawn));
      await tester.tap(plus);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(ring, drawn);
      await tester.pumpAndSettle();
      expect(ring, isNot(drawn));
    });

    testWidgets('it finishes when the answer switches the buttons off', (
      tester,
    ) async {
      var open = true;
      await pumpScreen(
        tester,
        _page(
          StatefulBuilder(
            builder: (context, update) => SignedChoiceBar(
              values: const [-1, 0, 1],
              onChosen: open ? (_) => update(() => open = false) : null,
            ),
          ),
        ),
        reduceMotion: false,
      );
      await tester.tap(plus);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.widget<FilledButton>(plus).enabled, isFalse);
      expect(size(tester), greaterThan(1.15));
      await tester.pumpAndSettle();
      expect(size(tester), 1);
    });

    testWidgets('buttons switched off under the finger come back', (
      tester,
    ) async {
      late StateSetter update;
      var open = true;
      await pumpScreen(
        tester,
        _page(
          StatefulBuilder(
            builder: (context, set) {
              update = set;
              return SignedChoiceBar(
                values: const [-1, 0, 1],
                onChosen: open ? (_) => fail('too late') : null,
              );
            },
          ),
        ),
        reduceMotion: false,
      );
      final finger = await tester.startGesture(tester.getCenter(plus));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 150));
      expect(size(tester), lessThan(1));
      update(() => open = false); // out of time
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(size(tester), 1);
      await finger.up();
    });

    for (final (name, system, settings) in [
      ('the phone', true, null),
      ('the settings', false, const AppSettings(reduceMotion: true)),
    ]) {
      testWidgets('nothing moves when $name asks for less motion', (
        tester,
      ) async {
        final got = <int>[];
        await pump(tester, got.add, reduceMotion: system, settings: settings);
        final finger = await tester.startGesture(tester.getCenter(plus));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(size(tester), 1);
        }
        await finger.up();
        expect(got, [1]);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(size(tester), 1);
        }
      });
    }
  });

  testWidgets('five choices: one row, or 3 + 2 when narrow', (tester) async {
    Future<int> rows(Map<int, String> captions, double scale) async {
      await pumpScreen(
        tester,
        _page(
          SignedChoiceBar(
            values: const [-2, -1, 0, 1, 2],
            captions: captions,
            onChosen: (_) {},
          ),
        ),
        size: const Size(320, 568),
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      return {
        for (final e in find.byType(FilledButton).evaluate())
          tester.getTopLeft(find.byWidget(e.widget)).dy,
      }.length;
    }

    expect(await rows(const {}, 1), 1);
    expect(await rows(const {}, 2), 2);
    expect(await rows(const {1: '2, 3, 7', -2: '10 to king'}, 1), 2);
  });

  testWidgets('action pad keeps its places and disables', (tester) async {
    final got = <PlayerAction>[];
    Future<List<Offset>> pump(Set<PlayerAction> enabled) async {
      await pumpScreen(
        tester,
        _page(ActionPad(enabled: enabled, onAction: got.add)),
      );
      return [
        for (final a in PlayerAction.values)
          tester.getCenter(find.text(a.label)),
      ];
    }

    final all = await pump(PlayerAction.values.toSet());
    await tester.tap(find.text('Split'));
    final few = await pump({PlayerAction.stand});
    await tester.tap(find.text('Split'));
    await tester.tap(find.text('Stand'));
    expect(few, all);
    expect(got, [PlayerAction.split, PlayerAction.stand]);

    await pumpScreen(
      tester,
      _page(
        ActionPad(enabled: const {}, onAction: got.add, showSurrender: false),
      ),
    );
    expect(find.text('Surrender'), findsNothing);
  });

  testWidgets('options mark right and wrong in words', (tester) async {
    final handle = tester.ensureSemantics();
    var got = -1;
    await pumpScreen(
      tester,
      _page(
        OptionList(options: const ['A', 'B', 'C'], onChosen: (i) => got = i),
      ),
    );
    await tester.tap(find.text('B'));
    expect(got, 1);
    expect(find.text('Right'), findsNothing);
    await pumpScreen(
      tester,
      _page(
        const OptionList(
          options: ['A', 'B', 'C'],
          onChosen: null,
          chosen: 1,
          correct: 2,
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp(r'^B\s+Not quite$')), findsOne);
    expect(find.bySemanticsLabel(RegExp(r'^C\s+Right$')), findsOne);
    expect(find.bySemanticsLabel('A'), findsOne);
    handle.dispose();
  });

  testWidgets('feedback announces once and speaks signs', (tester) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        if (message case {'type': 'announce', 'data': {'message': final m}}) {
          said.add(m as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    Widget panel(bool supported) => Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(supportsAnnounce: supported),
        child: const Scaffold(
          body: FeedbackPanel(correct: false, message: 'It is \u22121.'),
        ),
      ),
    );
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, panel(true));
    await tester.pump();
    await tester.pump();
    expect(said, ['Not quite. It is minus 1.']);
    bool live() => find
        .byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false),
        )
        .evaluate()
        .isNotEmpty;
    expect(live(), isFalse);
    await pumpScreen(tester, const SizedBox());
    await pumpScreen(tester, panel(false));
    expect(said, hasLength(1));
    expect(live(), isTrue);
    handle.dispose();
  });

  testWidgets('haptics follow the setting', (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    late BuildContext context;
    final probe = Builder(
      builder: (c) {
        context = c;
        return const SizedBox();
      },
    );
    await pumpScreen(tester, probe);
    Haptics.right(context);
    Haptics.wrong(context);
    Haptics.select(context);
    expect(calls, hasLength(3));
    await pumpScreen(
      tester,
      probe,
      settings: const AppSettings(haptics: false),
    );
    Haptics.right(context);
    expect(calls, hasLength(3));
  });
}

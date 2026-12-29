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

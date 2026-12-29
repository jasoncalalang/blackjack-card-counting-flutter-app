import 'package:ace_count/core/cards.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

final _five = PlayingCard.parse('5c');

Widget _page(Widget child) => Scaffold(body: Center(child: child));

/// Cards in a fan, by top-left corner.
List<Offset> _corners(WidgetTester tester) => [
  for (final e in find.byType(PlayingCardView).evaluate())
    tester.getTopLeft(find.byWidget(e.widget)),
];

void main() {
  testWidgets('every card and the back paint at every size', (tester) async {
    for (final width in [40.0, 56.0, 84.0, 200.0]) {
      await pumpScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: [
                for (final card in PlayingCard.deck())
                  PlayingCardView(card: card, width: width),
                PlayingCardView(card: null, width: width),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PlayingCardView).first),
        Size(width, width * PlayingCardView.aspect),
      );
    }
  });

  testWidgets('a hidden card never names itself', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(
      tester,
      _page(PlayingCardView(card: _five, width: 80, faceDown: true)),
    );
    expect(find.bySemanticsLabel('Face-down card'), findsOne);
    expect(find.bySemanticsLabel(RegExp('clubs')), findsNothing);
    await pumpScreen(
      tester,
      _page(PlayingCardView(card: _five, width: 80, tag: -1)),
    );
    expect(find.bySemanticsLabel('5 of clubs, minus 1'), findsOne);
    handle.dispose();
  });

  testWidgets('turning over takes the flip time, or none when still', (
    tester,
  ) async {
    Widget card(bool down) =>
        _page(PlayingCardView(card: _five, width: 80, faceDown: down));
    final down = ValueNotifier(true);
    addTearDown(down.dispose);
    for (final still in [false, true]) {
      down.value = true;
      await pumpScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: down,
          builder: (_, v, _) => card(v),
        ),
        reduceMotion: still,
      );
      await tester.pump();
      down.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.hasRunningAnimations, !still);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('keeps its shape inside tight width', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(children: [PlayingCardView(card: _five, width: 80)]),
      ),
    );
    expect(tester.getSize(find.byType(CustomPaint).last), const Size(80, 112));
  });

  testWidgets('tappable card: size, label, semantics and keyboard', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpScreen(
      tester,
      _page(
        PlayingCardView(
          card: _five,
          width: 40,
          selected: true,
          onTap: () => taps++,
        ),
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(
      tester.getSemantics(find.bySemanticsLabel('5 of clubs')),
      isSemantics(
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        isImage: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.byType(PlayingCardView));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    handle.dispose();
  });

  group('CardFan', () {
    Widget fan(
      String codes, {
      double box = 296,
      List<int>? tags,
      int down = 0,
    }) => _page(
      SizedBox(
        width: box,
        child: CardFan(
          cards: PlayingCard.parseAll(codes),
          width: 60,
          hidden: down,
          semanticLabel: 'Your hand, hard 16',
          tags: tags,
        ),
      ),
    );

    testWidgets('is one semantics node', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, fan('5c 9d', down: 1));
      expect(find.bySemanticsLabel('Your hand, hard 16'), findsOne);
      expect(find.bySemanticsLabel(RegExp('of clubs|Face-down')), findsNothing);
      expect(find.byType(PlayingCardView), findsNWidgets(3));
      handle.dispose();
    });

    testWidgets('spaces two, overlaps more, then wraps', (tester) async {
      await pumpScreen(tester, fan('5c 9d'));
      var at = _corners(tester);
      expect(at[1].dx - at[0].dx, 66);

      await pumpScreen(tester, fan('5c 9d 2c 3c'));
      at = _corners(tester);
      expect(at[1].dx - at[0].dx, closeTo(31.2, .1));
      expect({for (final o in at) o.dy}, hasLength(1));

      await pumpScreen(tester, fan('5c 9d 2c 3c As Ah Ad Ac 2d', box: 150));
      at = _corners(tester);
      expect({for (final o in at) o.dy}.length, greaterThan(1));
      final right = tester.getTopRight(find.byType(CardFan)).dx;
      expect(at.every((o) => o.dx + 60 <= right + .01), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a card never covers half of a 10', (tester) async {
      // Room for a step of 0.4 of a card: enough for one figure, not for two.
      Future<Set<double>> rows(String codes) async {
        await pumpScreen(tester, fan(codes, box: 60 + 3 * 24));
        return {for (final o in _corners(tester)) o.dy};
      }

      expect(await rows('9c 3d Ah Ks'), hasLength(1));
      expect(await rows('9c 3d Ah Ts'), hasLength(1), reason: 'on top');
      expect(await rows('Tc 3d Ah Ks'), hasLength(2));
      final at = _corners(tester);
      expect(at[1].dx - at[0].dx, greaterThanOrEqualTo(30));
    });

    testWidgets('tags do not cover each other', (tester) async {
      await pumpScreen(
        tester,
        fan('5c 9d 2c 3c As Kd Qd', tags: const [1, 0, 1, 1, -1, -1, -1]),
        textScale: 2,
      );
      final pills = [
        for (final e in find.byType(TagPill).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      expect(pills, hasLength(7));
      for (var i = 0; i < 7; i++) {
        for (var j = i + 1; j < 7; j++) {
          expect(pills[i].deflate(.5).overlaps(pills[j]), isFalse);
        }
      }
    });

    testWidgets('only cards added later slide in', (tester) async {
      final codes = ValueNotifier('5c');
      addTearDown(codes.dispose);
      await pumpScreen(
        tester,
        ValueListenableBuilder(
          valueListenable: codes,
          builder: (_, v, _) => fan(v),
        ),
        reduceMotion: false,
      );
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      codes.value = '5c 9d';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty hand', (tester) async {
      await pumpScreen(tester, fan(''));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('strip reads the caption with the card', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(
      tester,
      _page(CardStrip(cards: [_five], captions: const ['\u22122'])),
    );
    expect(find.bySemanticsLabel('5 of clubs, minus 2'), findsOne);
    handle.dispose();
  });
}

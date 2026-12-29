import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/features/onboarding/onboarding_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump.dart';

void main() {
  Future<List<StartPoint>> open(
    WidgetTester tester, {
    bool reduceMotion = true,
  }) async {
    final done = <StartPoint>[];
    await pumpScreen(
      tester,
      OnboardingScreen(onDone: done.add),
      reduceMotion: reduceMotion,
    );
    return done;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  for (final (label, start) in [
    ('New to blackjack', StartPoint.newcomer),
    ('I know blackjack, not counting', StartPoint.player),
    ('I already count', StartPoint.counter),
  ]) {
    testWidgets('three pages, starting as "$label"', (tester) async {
      final done = await open(tester);
      expect(find.text('1 of 3'), findsOneWidget);
      await tap(tester, 'Continue');
      await tap(tester, label);
      await tap(tester, 'Continue');
      expect(find.text(AppText.legal), findsOneWidget);
      expect(find.text(AppText.chips), findsOneWidget);
      expect(done, isEmpty);
      await tap(tester, 'I understand');
      expect(done, [start]);
    });
  }

  testWidgets('skip still shows the last page, which cannot be skipped', (
    tester,
  ) async {
    final done = await open(tester);
    await tap(tester, 'Skip');
    expect(find.text('Practice here, not at the table.'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await tap(tester, 'I understand');
    expect(done, [StartPoint.newcomer]);
  });

  testWidgets('back keeps the choice', (tester) async {
    final done = await open(tester);
    await tap(tester, 'Continue');
    await tap(tester, 'I already count');
    await tap(tester, 'Continue');
    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    await tap(tester, 'Skip');
    await tap(tester, 'I understand');
    expect(done, [StartPoint.counter]);
  });

  testWidgets('help is one tap away before agreeing', (tester) async {
    await open(tester);
    await tap(tester, 'Skip');
    await tap(tester, 'About gambling and help');
    expect(find.text('route:/about'), findsOneWidget);
  });

  testWidgets('the demo counts plus 1, then back to 0', (tester) async {
    await open(tester, reduceMotion: false);
    int rail() => tester.widget<CountRail>(find.byType(CountRail)).value;
    expect(find.byType(TagPill), findsNothing);
    expect(rail(), 0);
    await tester.pump(const Duration(milliseconds: 800));
    expect(rail(), 1);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byType(TagPill), findsNWidgets(3));
    expect(rail(), 0);
    await tester.pumpAndSettle();
  });

  testWidgets('labelled tap targets', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    for (final next in ['Continue', 'Continue', null]) {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      if (next != null) await tap(tester, next);
    }
    handle.dispose();
  });

  testLayouts(
    'onboarding',
    () => OnboardingScreen(onDone: (_) {}),
    after: (tester) async {
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('I understand'));
      expect(find.text('I understand').hitTestable(), findsOneWidget);
    },
  );
}

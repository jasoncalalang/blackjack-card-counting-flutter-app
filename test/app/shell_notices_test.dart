import 'package:ace_count/app/shell_notices.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

const _page = Scaffold(
  body: ShellNotices(child: Center(child: Text('page'))),
);

void main() {
  testWidgets('nothing to say', (tester) async {
    await pumpScreen(tester, _page);
    expect(find.byType(NoticeBar), findsNothing);
    expect(find.text('page'), findsOneWidget);
  });

  for (final (key, message) in [
    ('ace_count.progress', ShellNotices.lostProgress),
    ('ace_count.stats', ShellNotices.lostProgress),
    ('ace_count.settings', ShellNotices.lostSettings),
  ]) {
    testWidgets('unreadable $key is mentioned once', (tester) async {
      final services = await pumpScreen(
        tester,
        _page,
        store: MemoryKeyValueStore({key: 'not json'}),
      );
      expect(services.recovered, isTrue);
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticeBar), findsNothing);

      // A second shell in the same launch stays quiet.
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(MaterialPageRoute<void>(builder: (_) => _page));
      await tester.pumpAndSettle();
      expect(find.byType(NoticeBar), findsNothing);
    });
  }

  testWidgets('a failed save can be retried', (tester) async {
    final store = MemoryKeyValueStore();
    final services = await pumpScreen(tester, _page, store: store);
    store.failWrites = true;
    services.stats.recordCell('S17-DAS-NS', 'h16v10', false);
    await tester.pumpAndSettle();
    expect(find.text(ShellNotices.resultNotSaved), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text(ShellNotices.stillNotSaved), findsOneWidget);

    store.failWrites = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(NoticeBar), findsNothing);
    expect(store.values['ace_count.stats'], contains('h16v10'));
  });

  testWidgets('a failed save is read out', (tester) async {
    final semantics = tester.ensureSemantics();
    final store = MemoryKeyValueStore();
    final services = await pumpScreen(tester, _page, store: store);
    store.failWrites = true;
    services.stats.recordCell('S17-DAS-NS', 'h16v10', false);
    await tester.pumpAndSettle();
    expect(liveLabels(tester), [ShellNotices.resultNotSaved]);
    semantics.dispose();
  });

  testWidgets('a failed settings save has its own words', (tester) async {
    final store = MemoryKeyValueStore();
    final services = await pumpScreen(tester, _page, store: store);
    store.failWrites = true;
    services.settings.update((s) => s.copyWith(haptics: false));
    await tester.pumpAndSettle();
    expect(find.text(ShellNotices.settingNotSaved), findsOneWidget);
  });

  testLayouts(
    'failed save notice',
    () => _page,
    after: (tester) async {
      final stats = AppScope.of(tester.element(find.text('page'))).stats;
      (stats.saveFailed as ValueNotifier<bool>).value = true;
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('data that could not be read comes back', (tester) async {
    final store = MemoryKeyValueStore();
    final before = await AppServices.load(store);
    before.progress.setStep('one', 'a');
    await before.progress.retrySave();
    store.failReads = true;
    final services = await pumpScreen(tester, _page, store: store);
    expect(find.text(ShellNotices.notRead), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text(ShellNotices.stillNotRead), findsOneWidget);

    store.failReads = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(NoticeBar), findsNothing);
    expect(services.progress.of('one').stepId, 'a');
  });
}

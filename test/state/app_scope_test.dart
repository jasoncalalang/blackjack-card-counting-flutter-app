import 'dart:math';

import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('load starts with defaults even when the store fails', () async {
    final services = await AppServices.load(
      MemoryKeyValueStore()..failReads = true,
      newRandom: () => Random(3),
      now: () => DateTime(2026),
    );
    expect(services.recovered, isTrue);
    expect(services.settings.value.toJson(), const AppSettings().toJson());
    expect(services.newRandom().nextInt(1000), Random(3).nextInt(1000));
    services.progress.recordQuiz('l1', correct: 5, passed: true);
    expect(services.progress.of('l1').completedAt, DateTime(2026));
  });

  test('resetAll clears everything except onboarding', () async {
    final store = MemoryKeyValueStore();
    final services = await AppServices.load(store);
    services.settings.update(
      (s) => s.copyWith(onboarded: true, theme: AppThemeMode.dark),
    );
    services.progress.setStep('l1', 'a');
    services.stats.recordCell('S17', 'c', false);
    await services.resetAll();
    for (final s in [services, await AppServices.load(store)]) {
      expect(s.settings.value.onboarded, isTrue);
      expect(s.settings.value.theme, AppThemeMode.system);
      expect(s.progress.of('l1').stepId, isNull);
      expect(s.stats.mostMissed('S17'), isEmpty);
    }
  });

  testWidgets('only SettingsScope readers rebuild on a change', (tester) async {
    final services = await AppServices.load(MemoryKeyValueStore());
    var settingsBuilds = 0, serviceBuilds = 0;
    await tester.pumpWidget(
      AppScope(
        services: services,
        child: Column(
          children: [
            Builder(
              builder: (context) {
                settingsBuilds++;
                return Text(
                  SettingsScope.of(context).theme.name,
                  textDirection: TextDirection.ltr,
                );
              },
            ),
            Builder(
              builder: (context) {
                serviceBuilds++;
                expect(AppScope.of(context), same(services));
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    services.settings.update((s) => s.copyWith(theme: AppThemeMode.dark));
    await tester.pump();
    expect(find.text('dark'), findsOneWidget);
    expect((settingsBuilds, serviceBuilds), (2, 1));
  });

  testWidgets('maybeOf is null without a scope', (tester) async {
    await tester.pumpWidget(const SizedBox());
    expect(
      SettingsScope.maybeOf(tester.element(find.byType(SizedBox))),
      isNull,
    );
  });
}

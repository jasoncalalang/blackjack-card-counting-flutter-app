import 'package:ace_count/app/app.dart';
import 'package:ace_count/features/learn/lesson_screen.dart';
import 'package:ace_count/features/onboarding/onboarding_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the app starts at onboarding, then every destination opens', (
    tester,
  ) async {
    final services = await AppServices.load(MemoryKeyValueStore());
    await tester.pumpWidget(AceCountApp(services: services));
    expect(find.byType(OnboardingScreen), findsOneWidget);

    tester
        .widget<OnboardingScreen>(find.byType(OnboardingScreen))
        .onDone(services.settings.value.start);
    await tester.pumpAndSettle();
    expect(services.settings.value.onboarded, isTrue);
    expect(find.byType(LessonScreen), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    for (final name in ['Practice', 'Reference', 'Progress', 'Learn']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(name),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, name), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}

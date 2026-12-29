import 'package:ace_count/app/app.dart';
import 'package:ace_count/app/home_shell.dart';
import 'package:ace_count/app/router.dart';
import 'package:ace_count/app/shell_notices.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/counter/practice_counter_screen.dart';
import 'package:ace_count/features/drills/drill_screen.dart';
import 'package:ace_count/features/drills/practice_screen.dart';
import 'package:ace_count/features/learn/learn_screen.dart';
import 'package:ace_count/features/learn/lesson_screen.dart';
import 'package:ace_count/features/onboarding/onboarding_screen.dart';
import 'package:ace_count/features/reference/reference_screen.dart';
import 'package:ace_count/features/settings/about_screen.dart';
import 'package:ace_count/features/settings/settings_screen.dart';
import 'package:ace_count/features/table/table_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<AppServices> start(
    WidgetTester tester,
    MemoryKeyValueStore store, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final services = await AppServices.load(store);
    await tester.pumpWidget(AceCountApp(services: services));
    await tester.pumpAndSettle();
    return services;
  }

  Future<void> onboard(WidgetTester tester, String label) async {
    for (final text in ['Continue', label, 'Continue', 'I understand']) {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
  }

  for (final (label, start_, lesson) in [
    ('New to blackjack', StartPoint.newcomer, 'why_it_works'),
    ('I know blackjack, not counting', StartPoint.player, 'card_values'),
    ('I already count', StartPoint.counter, null),
  ]) {
    testWidgets('onboarding as "$label" happens once', (tester) async {
      final store = MemoryKeyValueStore();
      final services = await start(tester, store);
      await onboard(tester, label);
      expect(services.settings.value.start, start_);
      if (lesson == null) {
        expect(find.byType(LessonScreen), findsNothing);
        expect(find.byType(PracticeScreen), findsOneWidget);
      } else {
        final screen = tester.widget<LessonScreen>(find.byType(LessonScreen));
        expect(screen.args.lessonId, lesson);
      }

      await services.settings.retrySave();
      await tester.pumpWidget(const SizedBox());
      await start(tester, store);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(LearnScreen), findsOneWidget);
    });
  }

  testWidgets('unreadable progress is mentioned in the shell', (tester) async {
    final store = MemoryKeyValueStore({'ace_count.progress': '{"v":'});
    final ready = await AppServices.load(store);
    ready.settings.update((s) => s.copyWith(onboarded: true));
    await ready.settings.retrySave();
    store.values['ace_count.progress'] = '{"v":';
    await start(tester, store);
    expect(find.text(ShellNotices.lostProgress), findsOneWidget);
  });

  testWidgets('theme follows the setting', (tester) async {
    final services = await start(tester, MemoryKeyValueStore());
    Brightness shown() =>
        Theme.of(tester.element(find.byType(OnboardingScreen))).brightness;
    expect(shown(), Brightness.light);
    services.settings.update((s) => s.copyWith(theme: AppThemeMode.dark));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);
  });

  testWidgets('bar, rail or wide rail by width, keeping the page', (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    final services = await start(tester, store);
    services.settings.update((s) => s.copyWith(onboarded: true));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Reference'),
      ),
    );
    await tester.pumpAndSettle();
    final page = tester.state(find.byType(ReferenceScreen));

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    final rail = find.byType(NavigationRail);
    expect(tester.widget<NavigationRail>(rail).extended, isFalse);
    expect(tester.state(find.byType(ReferenceScreen)), same(page));

    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationRail>(rail).extended, isTrue);
    expect(tester.state(find.byType(ReferenceScreen)), same(page));
  });

  group('router', () {
    for (final (name, args, type) in [
      (AppRoutes.lesson, const LessonArgs('running_count'), LessonScreen),
      (AppRoutes.drill, const DrillArgs(DrillId.trueCount), DrillScreen),
      (AppRoutes.table, TablePreset.count, TableScreen),
      (AppRoutes.table, null, TableScreen),
      (AppRoutes.counter, null, PracticeCounterScreen),
      (AppRoutes.reference, const ReferenceArgs(), ReferenceScreen),
      (AppRoutes.reference, null, ReferenceScreen),
      (AppRoutes.settings, null, SettingsScreen),
      (AppRoutes.about, null, AboutScreen),
      (AppRoutes.lesson, null, HomeShell),
      (AppRoutes.lesson, 'running_count', HomeShell),
      (AppRoutes.drill, null, HomeShell),
      (AppRoutes.table, 3, HomeShell),
      (AppRoutes.reference, 'x', HomeShell),
      ('/nowhere', null, HomeShell),
    ]) {
      testWidgets('$name with $args opens $type', (tester) async {
        await tester.pumpWidget(const SizedBox());
        final route =
            onGenerateRoute(RouteSettings(name: name, arguments: args))!
                as MaterialPageRoute<void>;
        final screen = route.builder(tester.element(find.byType(SizedBox)));
        expect(screen.runtimeType, type);
      });
    }
  });

  testWidgets('the router hands on what it was given', (tester) async {
    await tester.pumpWidget(const SizedBox());
    T open<T>(String name, Object args) =>
        (onGenerateRoute(RouteSettings(name: name, arguments: args))!
                    as MaterialPageRoute<void>)
                .builder(tester.element(find.byType(SizedBox)))
            as T;

    final table = open<TableScreen>(
      AppRoutes.table,
      const TableArgs(
        TablePreset.bet,
        system: CountingSystem.hiLo,
        deviations: true,
      ),
    );
    expect(
      (table.preset, table.system, table.deviations),
      (TablePreset.bet, CountingSystem.hiLo, true),
    );
    expect(
      open<TableScreen>(AppRoutes.table, TablePreset.count).preset,
      TablePreset.count,
    );
    const lesson = LessonArgs('running_count', quizOnly: true);
    expect(open<LessonScreen>(AppRoutes.lesson, lesson).args, same(lesson));
    const drill = DrillArgs(DrillId.trueCount, level: 2);
    expect(open<DrillScreen>(AppRoutes.drill, drill).args, same(drill));
    const cell = ReferenceArgs(cell: 'h16v10');
    expect(open<ReferenceScreen>(AppRoutes.reference, cell).args, same(cell));
  });

  testWidgets('a settings change does not animate the theme', (tester) async {
    final services = await start(tester, MemoryKeyValueStore());
    services.settings.update((s) => s.copyWith(haptics: !s.haptics));
    await tester.pump();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('coming back to the app reads what was missing', (tester) async {
    final store = MemoryKeyValueStore()..failReads = true;
    final services = await start(tester, store);
    expect(services.unread, isTrue);
    store.failReads = false;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(services.unread, isFalse);
  });
}

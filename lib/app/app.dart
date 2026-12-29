import 'package:ace_count/app/home_shell.dart';
import 'package:ace_count/app/router.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/onboarding/onboarding_screen.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

// Two themes made from the same brightness are not equal, so building them again
// would animate the whole app on every settings change.
final _light = aceTheme(Brightness.light), _dark = aceTheme(Brightness.dark);

class AceCountApp extends StatelessWidget {
  const AceCountApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) => AppScope(
    services: services,
    child: Builder(
      builder: (context) => MaterialApp(
        title: 'Ace Count',
        debugShowCheckedModeBanner: false,
        theme: _light,
        darkTheme: _dark,
        themeMode: switch (SettingsScope.of(context).theme) {
          AppThemeMode.system => ThemeMode.system,
          AppThemeMode.light => ThemeMode.light,
          AppThemeMode.dark => ThemeMode.dark,
        },
        home: const _Home(),
        onGenerateRoute: onGenerateRoute,
      ),
    ),
  );
}

/// Onboarding on the first run, then the shell.
class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int _initialIndex = HomeShell.learn;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Storage that failed at launch may work by now.
    _lifecycle = AppLifecycleListener(
      onResume: () => AppScope.of(context).readAgain(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onboarded(StartPoint start) {
    _initialIndex = start == StartPoint.counter
        ? HomeShell.practice
        : HomeShell.learn;
    AppScope.of(context).settings
        .update((s) => s.copyWith(start: start, onboarded: true));
    final lesson = switch (start) {
      StartPoint.newcomer => 'why_it_works',
      StartPoint.player => 'card_values',
      StartPoint.counter => null,
    };
    if (lesson != null) {
      Navigator.of(context)
          .pushNamed(AppRoutes.lesson, arguments: LessonArgs(lesson));
    }
  }

  @override
  Widget build(BuildContext context) => SettingsScope.of(context).onboarded
      ? HomeShell(initialIndex: _initialIndex)
      : OnboardingScreen(onDone: _onboarded);
}

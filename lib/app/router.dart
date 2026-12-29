import 'package:ace_count/app/home_shell.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/counter/practice_counter_screen.dart';
import 'package:ace_count/features/drills/drill_screen.dart';
import 'package:ace_count/features/learn/lesson_screen.dart';
import 'package:ace_count/features/reference/reference_screen.dart';
import 'package:ace_count/features/settings/about_screen.dart';
import 'package:ace_count/features/settings/settings_screen.dart';
import 'package:ace_count/features/table/table_screen.dart';
import 'package:material_ui/material_ui.dart';

/// An unknown name, or a wrong or missing argument, goes to the shell. The
/// table and the reference have defaults, so they also accept no argument.
Route<void>? onGenerateRoute(RouteSettings s) {
  final screen = switch ((s.name, s.arguments)) {
    (AppRoutes.lesson, final LessonArgs args) => LessonScreen(args: args),
    (AppRoutes.drill, final DrillArgs args) => DrillScreen(args: args),
    (AppRoutes.table, final TableArgs args) => TableScreen(
      preset: args.preset,
      system: args.system,
      deviations: args.deviations,
    ),
    (AppRoutes.table, final TablePreset preset) => TableScreen(preset: preset),
    (AppRoutes.table, null) => const TableScreen(),
    (AppRoutes.counter, _) => const PracticeCounterScreen(),
    (AppRoutes.reference, final ReferenceArgs args) => ReferenceScreen(
      args: args,
    ),
    (AppRoutes.reference, null) => const ReferenceScreen(),
    (AppRoutes.settings, _) => const SettingsScreen(),
    (AppRoutes.about, _) => const AboutScreen(),
    _ => const HomeShell(),
  };
  return MaterialPageRoute<void>(settings: s, builder: (_) => screen);
}

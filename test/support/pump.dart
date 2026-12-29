import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:ace_count/ui/theme.dart';

/// Pumps [screen] inside AppScope and MaterialApp with aceTheme. Unknown
/// routes render `Text('route:<name>')` so navigation can be asserted.
Future<AppServices> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  MemoryKeyValueStore? store,
  AppSettings? settings,
  int seed = 1,
  DateTime Function()? now,
  bool reduceMotion = true,
  bool screenReader = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final services = await AppServices.load(
    store ?? MemoryKeyValueStore(),
    newRandom: () => Random(seed),
    now: now,
  );
  if (settings != null) services.settings.update((_) => settings);
  // Otherwise a second call in one test would keep the first screen, because
  // the navigator keeps its route.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: aceTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reduceMotion,
            accessibleNavigation: screenReader,
          ),
          child: child!,
        ),
        onGenerateInitialRoutes: (_) => [
          MaterialPageRoute<void>(builder: (_) => screen),
        ],
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => Scaffold(body: Text('route:${s.name}')),
        ),
      ),
    ),
  );
  await tester.pump();
  return services;
}

/// The arguments the route now on screen was opened with. For the pages
/// [pumpScreen] shows in place of the real ones.
Object? routeArguments(WidgetTester tester, String name) =>
    ModalRoute.of(tester.element(find.text('route:$name')))!.settings.arguments;

/// Runs [body] for the UX section 9 sizes at text scale 1 and 2, both themes.
void testLayouts(
  String name,
  Widget Function() screen, {
  AppSettings? settings,
  Future<void> Function(WidgetTester tester)? after,
}) {
  const sizes = [
    Size(320, 568),
    Size(390, 844),
    Size(568, 320),
    Size(844, 390),
    Size(820, 1180),
    Size(1180, 820),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets(
          '$name ${size.width.toInt()}x${size.height.toInt()} at $scale, ${brightness.name}',
          (tester) async {
            await pumpScreen(
              tester,
              screen(),
              size: size,
              textScale: scale,
              brightness: brightness,
              settings: settings,
            );
            await after?.call(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}

/// Labels of everything a screen reader is told about when it changes.
List<String> liveLabels(WidgetTester tester) {
  final labels = <String>[];
  void walk(SemanticsNode node) {
    if (node.flagsCollection.isLiveRegion) labels.add(node.label);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
  walk(owner.rootSemanticsNode!);
  return labels;
}

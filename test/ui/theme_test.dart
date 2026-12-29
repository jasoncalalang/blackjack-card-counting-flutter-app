import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump.dart';

double _ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  for (final b in Brightness.values) {
    test('contrast, ${b.name}', () {
      final theme = aceTheme(b);
      final s = theme.colorScheme;
      final c = theme.extension<AceColors>()!;
      final text = <String, (Color, Color)>{
        'onSurface': (s.onSurface, s.surface),
        'onSurface on container': (s.onSurface, s.surfaceContainerHigh),
        'onSurfaceVariant': (s.onSurfaceVariant, s.surface),
        'onSurfaceVariant on highest': (
          s.onSurfaceVariant,
          s.surfaceContainerHighest,
        ),
        'primary': (s.onPrimary, s.primary),
        'primary on page': (s.primary, s.surface),
        'primaryContainer': (s.onPrimaryContainer, s.primaryContainer),
        'plus': (c.plus, s.surface),
        'plusContainer': (c.onPlusContainer, c.plusContainer),
        'zero': (c.zero, s.surface),
        'zeroContainer': (c.onZeroContainer, c.zeroContainer),
        'minus': (c.minus, s.surfaceContainerHigh),
        'minusContainer': (c.onMinusContainer, c.minusContainer),
        'right': (c.right, s.surface),
        'rightContainer': (c.onRightContainer, c.rightContainer),
        'wrong': (c.wrong, s.surface),
        'wrongContainer': (c.onWrongContainer, c.wrongContainer),
        'onTable': (c.onTable, c.table),
        'onTableMuted': (c.onTableMuted, c.table),
        'onTable raised': (c.onTable, c.tableRaised),
        'cardInk': (c.cardInk, c.cardFace),
        'cardRose': (c.cardRose, c.cardFace),
        'cardBlue': (c.cardBlue, c.cardFace),
        'cardTeal': (c.cardTeal, c.cardFace),
        'cardBack': (c.cardBackLine, c.cardBack),
      };
      text.forEach(
        (name, p) =>
            expect(_ratio(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name),
      );
      final lines = <String, (Color, Color)>{
        'outline': (s.outline, s.surface),
        'tableLine': (c.tableLine, c.table),
        'cardEdge': (c.cardEdge, s.surface),
      };
      lines.forEach(
        (name, p) =>
            expect(_ratio(p.$1, p.$2), greaterThanOrEqualTo(3), reason: name),
      );
    });

    testWidgets('chart and table button contrast, ${b.name}', (tester) async {
      late BuildContext context;
      await pumpScreen(
        tester,
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
        brightness: b,
      );
      for (final code in ['H', 'S', 'D', 'Ds', 'P', 'Rh', 'Rs', 'Rp']) {
        final (fill, ink) = chartColors(context, code);
        expect(_ratio(fill, ink), greaterThanOrEqualTo(4.5), reason: code);
      }
      final filled = tableFilledStyle(context);
      expect(
        _ratio(
          filled.backgroundColor!.resolve({})!,
          filled.foregroundColor!.resolve({})!,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('motion is off for the system and for the setting', (
    tester,
  ) async {
    late Duration got;
    Widget probe() => Builder(
      builder: (context) {
        got = motionOf(context, Motion.bead);
        return const SizedBox();
      },
    );
    await pumpScreen(tester, probe());
    expect(got, Duration.zero);
    await pumpScreen(tester, probe(), reduceMotion: false);
    expect(got, Motion.bead);
    await pumpScreen(
      tester,
      probe(),
      reduceMotion: false,
      settings: const AppSettings(reduceMotion: true),
    );
    expect(got, Duration.zero);
  });

  test('gutters', () {
    expect([320.0, 390.0, 600.0].map(Space.gutter), [12, 16, 24]);
  });
}

import 'package:ace_count/features/settings/about_screen.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump.dart';

void main() {
  testWidgets('carries every fixed statement', (tester) async {
    await pumpScreen(tester, const AboutScreen());
    for (final text in [
      AppText.practiceOnly,
      AppText.legal,
      AppText.edge,
      AppText.chips,
      AppText.help,
      AppText.privacy,
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('opens the licences', (tester) async {
    await pumpScreen(tester, const AboutScreen());
    final button = find.text('Open source licences');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testLayouts('about', () => const AboutScreen());
}

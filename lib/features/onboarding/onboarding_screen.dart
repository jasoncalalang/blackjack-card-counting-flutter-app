import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final ValueChanged<StartPoint> onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // STUB(home-settings-stats): one page instead of three.
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        child: ContentWidth(
          max: Space.proseMax,
          child: Column(
            children: [
              const Text(AppText.legal),
              const SizedBox(height: Space.l),
              const Text(AppText.chips),
              const SizedBox(height: Space.xl),
              FilledButton(
                onPressed: () => widget.onDone(StartPoint.newcomer),
                child: const Text('I understand'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

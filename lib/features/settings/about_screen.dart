import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  // STUB(home-settings-stats)
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About')),
    body: const SingleChildScrollView(
      child: ContentWidth(child: Text(AppText.legal)),
    ),
  );
}

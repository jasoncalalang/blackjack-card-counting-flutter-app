import 'package:ace_count/core/routes.dart';
import 'package:material_ui/material_ui.dart';

class DrillScreen extends StatefulWidget {
  const DrillScreen({super.key, required this.args});
  final DrillArgs args;

  @override
  State<DrillScreen> createState() => _DrillScreenState();
}

class _DrillScreenState extends State<DrillScreen> {
  // STUB(drills-count)
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.args.id.title)),
    body: const SizedBox.shrink(),
  );
}

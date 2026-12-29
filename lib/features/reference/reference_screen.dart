import 'package:ace_count/core/routes.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class ReferenceScreen extends StatefulWidget {
  const ReferenceScreen({super.key, this.args = const ReferenceArgs()});
  final ReferenceArgs args;

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen> {
  // STUB(counter-and-reference)
  @override
  Widget build(BuildContext context) =>
      const DestinationScaffold(title: 'Reference', body: SizedBox.shrink());
}

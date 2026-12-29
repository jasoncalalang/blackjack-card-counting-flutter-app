import 'package:ace_count/core/routes.dart';
import 'package:material_ui/material_ui.dart';

class TableScreen extends StatefulWidget {
  const TableScreen({super.key, this.preset = TablePreset.custom});
  final TablePreset preset;

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  // STUB(table-ui)
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.preset.title)),
    body: const SizedBox.shrink(),
  );
}

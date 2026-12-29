import 'package:ace_count/core/routes.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolling page body with the shared width and gutters.
class ReferencePage extends StatelessWidget {
  const ReferencePage({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    padding: const EdgeInsets.symmetric(vertical: Space.l),
    child: ContentWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// What the page is based on, with a way to change it in Settings.
class InForce extends StatelessWidget {
  const InForce({super.key, required this.text, required this.changes});
  final String text;
  final String changes; // 'table rules', for screen readers

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Space.s,
    children: [
      Text(text, style: Theme.of(context).textTheme.titleSmall),
      TextButton(
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.settings),
        child: Text('Change', semanticsLabel: 'Change $changes'),
      ),
    ],
  );
}

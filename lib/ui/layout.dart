import 'package:ace_count/core/routes.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Lesson and drill shell: X, title, progress, scrolling middle, pinned bottom
/// (at most 45% of height, scrolls inside). Landscape or >= 840 wide: exhibit
/// left, body and bottom right.
class StepScaffold extends StatelessWidget {
  const StepScaffold({
    super.key,
    required this.title,
    required this.onClose,
    this.progressText,
    this.progress,
    this.trailing,
    this.exhibit,
    required this.body,
    required this.bottom,
  });
  final String title;
  final VoidCallback onClose;
  final String? progressText; // '4 of 9'
  final double? progress; // 0..1
  final Widget? trailing, exhibit;
  final Widget body, bottom;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          onPressed: onClose,
          icon: const Icon(Icons.close),
        ),
        title: Text(title),
        actions: [
          if (progressText case final text?) Center(child: Text(text)),
          ?trailing,
          const SizedBox(width: Space.l),
        ],
        bottom: progress == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(value: progress, minHeight: 4),
              ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: ContentWidth(
                    max: Space.proseMax,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [?exhibit, body],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.45),
                child: SingleChildScrollView(
                  child: ContentWidth(max: Space.proseMax, child: bottom),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scaffold for the four destinations: app bar with title and settings gear.
class DestinationScaffold extends StatelessWidget {
  const DestinationScaffold({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
  });
  final String title;
  final Widget body;
  final PreferredSizeWidget? bottom;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        bottom: bottom,
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}

/// Bordered panel, radius 16. Never nest.
class AcePanel extends StatelessWidget {
  const AcePanel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Centres and limits width, with the right gutter.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.max = 720});
  final Widget child;
  final double max;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return LayoutBuilder(
      builder: (context, box) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: Space.gutter(box.maxWidth),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Label and value; stacks when text is large.
class LabelValue extends StatelessWidget {
  const LabelValue(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return largeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(label), Text(value)],
          )
        : Row(
            children: [
              Expanded(child: Text(label)),
              Flexible(child: Text(value)),
            ],
          );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key}); // header semantics
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.headlineSmall),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        if (actionLabel case final label?)
          TextButton(onPressed: onAction, child: Text(label)),
      ],
    );
  }
}

class NoticeBar extends StatelessWidget {
  const NoticeBar({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    // STUB(shared-widgets): plain placeholder.
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(Space.m),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s,
          children: [
            Text(message),
            if (actionLabel case final label?)
              TextButton(onPressed: onAction, child: Text(label)),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet under 600 wide, dialog above. Pinned [actions].
Future<T?> showAceSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  List<Widget> Function(BuildContext context)? actions,
}) =>
    // STUB(shared-widgets): plain placeholder.
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(title),
            Flexible(child: SingleChildScrollView(child: builder(context))),
            ...?actions?.call(context),
          ],
        ),
      ),
    );
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String yes,
  String no = 'Cancel',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(no),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

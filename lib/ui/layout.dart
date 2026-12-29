import 'dart:math' as math;

import 'package:ace_count/core/routes.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Lesson and drill shell: X, title, progress, scrolling middle, pinned bottom
/// (at most 45% of height, or 60% with large text; scrolls inside). [footer]
/// is part of that area and stays in reach: it only scrolls with the rest when
/// the screen is too short to hold it still. Landscape or >= 840 wide: exhibit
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
    this.footer,
  });
  final String title;
  final VoidCallback onClose;
  final String? progressText; // '4 of 9'
  final double? progress; // 0..1
  final Widget? trailing, exhibit, footer;
  final Widget body, bottom;

  @override
  Widget build(BuildContext context) {
    // When the title needs the whole bar, the rest moves below it.
    final stacked =
        largeText(context) ||
        (trailing != null && MediaQuery.sizeOf(context).width < 360);
    final progressText = this.progressText;
    final status = [
      if (progressText != null)
        Text(progressText, style: Theme.of(context).textTheme.titleSmall),
      ?trailing,
    ];
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: onClose,
          icon: const Icon(Icons.close),
        ),
        titleSpacing: 0,
        title: Text(title),
        actions: stacked || status.isEmpty
            ? null
            : [
                for (final (i, s) in status.indexed)
                  Padding(
                    padding: EdgeInsets.only(left: i == 0 ? Space.s : Space.m),
                    child: Center(widthFactor: 1, child: s),
                  ),
                const SizedBox(width: Space.l),
              ],
        bottom: progress == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: Semantics(
                  label: progressText == null ? null : 'Step $progressText',
                  excludeSemantics: progressText != null,
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0, 1).toDouble(),
                    minHeight: 4,
                    semanticsLabel: 'Progress',
                  ),
                ),
              ),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            final split = exhibit != null && (w >= 840 || (w > h && w >= 480));
            final statusRow = stacked && status.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: Wrap(
                      spacing: Space.m,
                      runSpacing: Space.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: status,
                    ),
                  )
                : null;
            final share = largeText(context) ? 0.6 : 0.45;
            if (!split) {
              return _column(h * share, [
                ?statusRow,
                if (exhibit case final exhibit?) ...[
                  exhibit,
                  const SizedBox(height: Space.l),
                ],
                body,
              ]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.symmetric(vertical: Space.m),
                      child: ContentWidth(max: Space.proseMax, child: exhibit!),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
                // A phone on its side is short, so answers may take more of it.
                Expanded(
                  child: _column(h * (h < 480 ? 0.6 : share), [
                    ?statusRow,
                    body,
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static const _roomForFooter = 200.0;

  Widget _column(double bottomMax, List<Widget> middle) {
    final pinned = footer != null && bottomMax >= _roomForFooter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.l),
            child: ContentWidth(
              max: Space.proseMax,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: middle,
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: bottomMax),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  primary: false,
                  padding: EdgeInsets.only(
                    top: Space.s,
                    bottom: pinned ? 0 : Space.s,
                  ),
                  child: ContentWidth(
                    max: Space.proseMax,
                    child: pinned || footer == null
                        ? bottom
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [bottom, footer!],
                          ),
                  ),
                ),
              ),
              if (pinned)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s),
                  child: ContentWidth(max: Space.proseMax, child: footer!),
                ),
            ],
          ),
        ),
      ],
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      bottom: bottom,
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.settings),
          icon: const Icon(Icons.settings_outlined),
        ),
        const SizedBox(width: Space.xs),
      ],
    ),
    body: SafeArea(top: false, child: body),
  );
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
    final scheme = Theme.of(context).colorScheme;
    final content = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      color: scheme.brightness == Brightness.light
          ? scheme.surfaceContainerLowest
          : scheme.surfaceContainer,
      child: onTap == null
          ? content
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: content,
                ),
              ),
            ),
    );
  }
}

/// Centres and limits width, with the right gutter. The child gets the full
/// width up to [max].
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.max = 720});
  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth.isFinite
          ? math.min(max, box.maxWidth - 2 * Space.gutter(box.maxWidth))
          : max;
      return Center(
        heightFactor: 1,
        child: SizedBox(width: math.max(0, width), child: child),
      );
    },
  );
}

/// Label and value; stacks when text is large.
class LabelValue extends StatelessWidget {
  const LabelValue(this.label, this.value, {super.key});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = Text(
      label,
      style: text.bodyMedium!.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    final stacked = largeText(context);
    final amount = Text(
      value,
      semanticsLabel: spokenText(value),
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: text.titleSmall!.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, amount],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: Space.m,
                children: [
                  Flexible(flex: 3, child: name),
                  Flexible(flex: 2, child: amount),
                ],
              ),
      ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.l,
      vertical: Space.xl,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge!
              .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (actionLabel case final label?) ...[
          const SizedBox(height: Space.l),
          OutlinedButton(onPressed: onAction, child: Text(label)),
        ],
      ],
    ),
  );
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
    final scheme = Theme.of(context).colorScheme;
    final words = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 20, color: scheme.onSurfaceVariant),
        const SizedBox(width: Space.s),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium!
                .copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
    final action = actionLabel == null
        ? null
        : TextButton(onPressed: onAction, child: Text(actionLabel!));
    return Material(
      color: scheme.surfaceContainerHigh,
      child: LayoutBuilder(
        builder: (context, box) => Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Space.gutter(box.maxWidth),
            vertical: action == null ? Space.m : Space.xs,
          ),
          child: action == null
              ? words
              : box.maxWidth >= 480 && !largeText(context)
              ? Row(
                  children: [
                    Expanded(child: words),
                    const SizedBox(width: Space.s),
                    action,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s),
                      child: words,
                    ),
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                ),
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
}) {
  final still = motionOf(context, Motion.step) == Duration.zero;
  final style = still ? AnimationStyle.noAnimation : null;
  if (MediaQuery.sizeOf(context).width >= 600) {
    return showDialog<T>(
      context: context,
      animationStyle: style,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _SheetBody(title: title, builder: builder, actions: actions),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: style,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _SheetBody(title: title, builder: builder, actions: actions),
    ),
  );
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.title,
    required this.builder,
    required this.actions,
  });
  final String title;
  final WidgetBuilder builder;
  final List<Widget> Function(BuildContext context)? actions;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: LayoutBuilder(
      builder: (context, box) {
        final actions = this.actions?.call(context) ?? const <Widget>[];
        final gutter = Space.gutter(box.maxWidth);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.fromLTRB(gutter, Space.s, gutter, Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: SectionTitle(title),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.xs),
                    builder(context),
                  ],
                ),
              ),
            ),
            if (actions.isNotEmpty) ...[
              const Divider(),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.45),
                child: SingleChildScrollView(
                  primary: false,
                  padding: EdgeInsets.symmetric(
                    horizontal: gutter,
                    vertical: Space.m,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.s,
                    children: actions,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// True only when [yes] is chosen.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String yes,
  String no = 'Cancel',
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: motionOf(context, Motion.step) == Duration.zero
          ? AnimationStyle.noAnimation
          : null,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actionsOverflowButtonSpacing: Space.s,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(no),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

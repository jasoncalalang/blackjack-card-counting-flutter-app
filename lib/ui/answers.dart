import 'dart:math' as math;

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Children side by side at equal width and height.
Widget _equalRow(List<Widget> children) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s,
    children: [for (final c in children) Expanded(child: c)],
  ),
);

/// Tag buttons in ascending order. Five or more wrap 3 + 2 when narrow.
class SignedChoiceBar extends StatelessWidget {
  const SignedChoiceBar({
    super.key,
    required this.values,
    required this.onChosen,
    this.captions = const {},
    this.minHeight = 56,
  });
  final List<int> values;
  final ValueChanged<int>? onChosen;
  final Map<int, String> captions; // value -> '2 to 6'
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final sorted = [...values]..sort();
    final scaler = MediaQuery.textScalerOf(context);
    final least = captions.isEmpty
        ? math.max(48.0, scaler.scale(20) * 1.5 + 8)
        : math.max(88.0, scaler.scale(13) * 5 + 16);
    return LayoutBuilder(
      builder: (context, box) {
        final n = sorted.length;
        final oneRow = n < 5 || n * least + (n - 1) * Space.s <= box.maxWidth;
        final first = oneRow ? n : (n / 2).ceil();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s,
          children: [
            if (n > 0)
              _equalRow([
                for (final v in sorted.take(first)) _button(context, v),
              ]),
            if (first < n)
              _equalRow([
                for (final v in sorted.skip(first)) _button(context, v),
              ]),
          ],
        );
      },
    );
  }

  // Keyed by value, so another value in the same place does not take over a
  // running animation.
  Widget _button(BuildContext context, int v) => _ValueButton(
    key: ValueKey(v),
    value: v,
    caption: captions[v],
    minHeight: minHeight,
    onChosen: onChosen,
  );
}

/// Dips while it is pressed. When chosen, its number bounces and a ring spreads
/// from its edge. Nothing waits for this: it only shows that the tap counted,
/// and it starts again if the next tap comes sooner.
class _ValueButton extends StatefulWidget {
  const _ValueButton({
    super.key,
    required this.value,
    required this.caption,
    required this.minHeight,
    required this.onChosen,
  });
  final int value;
  final String? caption;
  final double minHeight;
  final ValueChanged<int>? onChosen;
  @override
  State<_ValueButton> createState() => _ValueButtonState();
}

class _ValueButtonState extends State<_ValueButton>
    with TickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: Motion.press,
    reverseDuration: Motion.feedback,
  );
  late final _choose = AnimationController(
    vsync: this,
    duration: Motion.choose,
    value: 1,
  );
  late final _dip = Tween(
    begin: 1.0,
    end: 0.95,
  ).animate(CurvedAnimation(parent: _press, curve: Curves.easeOut));
  late final _bounce = TweenSequence([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.3,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.3,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 65,
    ),
  ]).animate(_choose);
  final _states = WidgetStatesController();
  bool _pressed = false;

  bool get _still => motionOf(context, Motion.choose) == Duration.zero;

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStates);
  }

  void _onStates() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed == _pressed) return;
    _pressed = pressed;
    if (!pressed) {
      _press.reverse();
    } else if (!_still) {
      _press.forward();
    }
  }

  void _chosen() {
    if (!_still) _choose.forward(from: 0);
    widget.onChosen!(widget.value);
  }

  @override
  void dispose() {
    _states.dispose();
    _press.dispose();
    _choose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = AceColors.of(context).forValue(widget.value);
    final text = Theme.of(context).textTheme;
    final button = FilledButton(
      statesController: _states,
      style:
          FilledButton.styleFrom(
            minimumSize: Size(48, widget.minHeight),
            padding: const EdgeInsets.all(Space.xs),
            backgroundColor: fill,
            foregroundColor: ink,
            disabledBackgroundColor: fill,
            disabledForegroundColor: ink.withValues(alpha: 0.7),
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (s) => BorderSide(
                color: s.contains(WidgetState.disabled)
                    ? ink.withValues(alpha: 0.3)
                    : ink,
                width: s.contains(WidgetState.focused) ? 3 : 1.5,
              ),
            ),
          ),
      onPressed: widget.onChosen == null ? null : _chosen,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: _bounce,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                signed(widget.value),
                semanticsLabel: spokenSigned(widget.value),
                maxLines: 1,
                style: text.titleLarge!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (widget.caption case final caption?)
            Text(caption, textAlign: TextAlign.center, style: text.bodySmall),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _dip,
      child: CustomPaint(
        foregroundPainter: _RingPainter(_choose, ink),
        child: button,
      ),
      // Touches use the full size, so a quick second tap at the edge counts.
      builder: (context, child) => Transform.scale(
        scale: _dip.value,
        transformHitTests: false,
        child: child,
      ),
    );
  }
}

/// A ring that leaves the edge of the button and fades within the gap to the
/// next one.
class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.colour) : super(repaint: progress);
  final Animation<double> progress;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 1) return;
    final out = Space.s * Curves.easeOut.transform(t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(out),
        Radius.circular(12 + out),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = colour.withValues(alpha: colour.a * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.colour != colour;
}

/// Hit and Stand filled, the rest outlined. Positions never move.
class ActionPad extends StatelessWidget {
  const ActionPad({
    super.key,
    required this.enabled,
    required this.onAction,
    this.showSurrender = true,
    this.onTable = false,
    this.column = false,
  });
  final Set<PlayerAction> enabled;
  final ValueChanged<PlayerAction> onAction;
  final bool showSurrender, onTable, column;

  @override
  Widget build(BuildContext context) {
    final first = [
      _button(context, PlayerAction.hit),
      _button(context, PlayerAction.stand),
    ];
    final second = [
      _button(context, PlayerAction.doubleDown),
      _button(context, PlayerAction.split),
    ];
    final surrender = [
      if (showSurrender) _button(context, PlayerAction.surrender),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s,
      children: [
        if (column) ...[
          ...first,
          ...second,
          ...surrender,
        ] else ...[
          _equalRow(first),
          if (largeText(context)) ...[
            _equalRow(second),
            ...surrender,
          ] else
            _equalRow([...second, ...surrender]),
        ],
      ],
    );
  }

  Widget _button(BuildContext context, PlayerAction a) {
    final onPressed = enabled.contains(a) ? () => onAction(a) : null;
    const padding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    );
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(a.label, maxLines: 1, softWrap: false),
    );
    return switch (a) {
      PlayerAction.hit || PlayerAction.stand => FilledButton(
        style: (onTable ? tableFilledStyle(context) : const ButtonStyle())
            .copyWith(padding: padding),
        onPressed: onPressed,
        child: label,
      ),
      _ => OutlinedButton(
        style: (onTable ? tableOutlinedStyle(context) : const ButtonStyle())
            .copyWith(padding: padding),
        onPressed: onPressed,
        child: label,
      ),
    };
  }
}

/// Vertical list of tappable options. After answering, marks right and wrong.
class OptionList extends StatelessWidget {
  const OptionList({
    super.key,
    required this.options,
    required this.onChosen,
    this.chosen,
    this.correct,
  });
  final List<String> options;
  final ValueChanged<int>? onChosen;
  final int? chosen, correct; // set correct only once answered

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.s,
    children: [
      for (final (i, option) in options.indexed) _option(context, i, option),
    ],
  );

  Widget _option(BuildContext context, int i, String option) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final c = AceColors.of(context);
    final onChosen = this.onChosen;
    final picked = i == chosen;
    final (Color, Color, IconData, String)? mark = switch (correct) {
      null => null,
      final correct when i == correct => (
        c.rightContainer,
        c.onRightContainer,
        Icons.check_circle_outline,
        'Right',
      ),
      _ when picked => (
        c.wrongContainer,
        c.onWrongContainer,
        Icons.highlight_off,
        'Not quite',
      ),
      _ => null,
    };
    final (fill, ink) = switch (mark) {
      (final fill, final ink, _, _) => (fill, ink),
      null when picked => (scheme.primaryContainer, scheme.onPrimaryContainer),
      null => (null, scheme.onSurface),
    };
    return MergeSemantics(
      child: Semantics(
        selected: picked,
        inMutuallyExclusiveGroup: true,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.l,
              vertical: Space.m,
            ),
            alignment: Alignment.centerLeft,
            backgroundColor: fill,
            disabledBackgroundColor: fill,
            foregroundColor: ink,
            disabledForegroundColor: ink,
          ),
          onPressed: onChosen == null ? null : () => onChosen(i),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option,
                      semanticsLabel: spokenText(option),
                      style: text.bodyLarge,
                    ),
                    if (mark case (_, _, _, final word))
                      Text(word, style: text.labelMedium),
                  ],
                ),
              ),
              if (mark case (_, _, final icon, _)) ...[
                const SizedBox(width: Space.s),
                Icon(icon, size: 24, color: ink),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:ace_count/core/counting.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only. hidden: bead parked at centre with an eye-off icon, no value
/// anywhere, semantics '<label>, hidden'.
class CountRail extends StatelessWidget {
  const CountRail({
    super.key,
    required this.value,
    required this.label,
    this.hidden = false,
    this.onTable = false,
    this.start,
  });
  final int value;
  final String label;
  final bool hidden, onTable;
  final int? start; // KO: ring at the starting count and a tick at +4

  @override
  Widget build(BuildContext context) {
    if (hidden) {
      return Semantics(
        container: true,
        label: '$label, hidden',
        excludeSemantics: true,
        child: _Rail(value: null, min: -10, max: 10, onTable: onTable),
      );
    }
    // The scale snaps to a few sizes so the bead moves along a steady line.
    final reach = [
      value.abs(),
      if (start case final start?) ...[start.abs(), _koKey],
    ].reduce(math.max);
    final span = [
      5,
      10,
      20,
      40,
      80,
    ].firstWhere((s) => reach <= s, orElse: () => (reach / 80).ceil() * 80);
    return Semantics(
      container: true,
      label: label,
      value: spokenSigned(value),
      excludeSemantics: true,
      child: _Rail(
        value: value,
        min: -span,
        max: span,
        onTable: onTable,
        start: start,
      ),
    );
  }

  static const _koKey = 4;
}

/// The line, its ticks and the bead. [value] null: hidden.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.value,
    required this.min,
    required this.max,
    required this.onTable,
    this.start,
    this.animate = true,
    this.focused = false,
    this.answered = true,
  });
  final int? value, start;
  final int min, max;
  final bool onTable, animate, focused, answered;

  static double beadWidth(BuildContext context) =>
      math.max(52, MediaQuery.textScalerOf(context).scale(17) * 2.4 + 8);

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final value = this.value;
    final (fill, ink) = c.forValue(answered ? value ?? 0 : 0);
    final scaler = MediaQuery.textScalerOf(context);
    final beadH = math.max(32.0, scaler.scale(24) + 8);
    final beadW = beadWidth(context);
    final line = onTable ? c.tableLine : scheme.outline;
    final keyStyle = text.labelSmall!.copyWith(
      color: onTable ? c.onTableMuted : scheme.onSurfaceVariant,
    );
    final keyHeight = start == null ? 0.0 : scaler.scale(16) + 2;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.isFinite ? box.maxWidth : 280.0;
        final travel = math.max(0.0, width - beadW);
        double at(int v) => travel * ((v - min) / (max - min)).clamp(0, 1);
        final keyW = scaler.scale(12) * 2.5;
        return SizedBox(
          width: width,
          height: beadH + 12 + keyHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RailPainter(
                    min: min,
                    max: max,
                    inset: beadW / 2,
                    y: beadH / 2,
                    line: line,
                    start: start,
                  ),
                ),
              ),
              if (start != null)
                Positioned(
                  left: at(CountRail._koKey) + beadW / 2 - keyW / 2,
                  bottom: 0,
                  width: keyW,
                  child: Text(
                    signed(CountRail._koKey),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    style: keyStyle,
                  ),
                ),
              AnimatedPositioned(
                duration: animate
                    ? motionOf(context, Motion.bead)
                    : Duration.zero,
                curve: Curves.easeOutCubic,
                left: value == null ? travel / 2 : at(value),
                top: 0,
                width: beadW,
                height: beadH,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(beadH / 2),
                    border: Border.all(
                      color: focused ? scheme.primary : ink,
                      width: focused ? 3 : 1.5,
                    ),
                  ),
                  child: Center(
                    child: value == null
                        ? Icon(
                            Icons.visibility_off_outlined,
                            size: 20,
                            color: ink,
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                answered ? signed(value) : '?',
                                maxLines: 1,
                                softWrap: false,
                                style: text.titleMedium!.copyWith(
                                  color: ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.min,
    required this.max,
    required this.inset,
    required this.y,
    required this.line,
    required this.start,
  });
  final int min, max;
  final int? start;
  final double inset, y;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final run = math.max(0.0, size.width - 2 * inset);
    double x(num v) => inset + run * (v - min) / (max - min);
    final p = Paint()
      ..color = line
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(inset, y), Offset(size.width - inset, y), p);
    final step = math.max(1, ((max - min) / 10).ceil());
    for (var v = (min / step).ceil() * step; v <= max; v += step) {
      final len = v == 0 ? 14.0 : 6.0;
      canvas.drawLine(
        Offset(x(v), y - len),
        Offset(x(v), y + len),
        p..strokeWidth = v == 0 ? 2.5 : 1.5,
      );
    }
    final start = this.start;
    if (start == null) return;
    canvas.drawLine(
      Offset(x(CountRail._koKey), y - 10),
      Offset(x(CountRail._koKey), y + 14),
      p..strokeWidth = 4,
    );
    canvas.drawCircle(
      Offset(x(start), y),
      6,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_RailPainter o) =>
      o.min != min ||
      o.max != max ||
      o.start != start ||
      o.inset != inset ||
      o.y != y ||
      o.line != line;
}

/// Answerable: drag or tap, always with 48x48 minus and plus buttons.
/// Slider semantics, arrow keys. Until [answered], the bead waits at [value]
/// with a question mark, and a tap there chooses that value.
class AnswerRail extends StatelessWidget {
  const AnswerRail({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.min = -20,
    this.max = 20,
    this.onTable = false,
    this.answered = true,
  });
  final int value, min, max;
  final ValueChanged<int>? onChanged; // null: locked
  final String label;
  final bool onTable, answered;

  @override
  Widget build(BuildContext context) {
    void set(int v) => _set(context, v);
    final locked = onChanged == null;
    return Row(
      children: [
        _StepButton(
          icon: Icons.remove,
          tooltip: '$label, one less',
          onTable: onTable,
          onPressed: locked || value <= min ? null : () => set(value - 1),
        ),
        Expanded(
          child: _RailInput(rail: this, onSet: set),
        ),
        _StepButton(
          icon: Icons.add,
          tooltip: '$label, one more',
          onTable: onTable,
          onPressed: locked || value >= max ? null : () => set(value + 1),
        ),
      ],
    );
  }

  void _set(BuildContext context, int v) {
    final next = v.clamp(min, max);
    if (onChanged == null || (answered && next == value)) return;
    Haptics.select(context);
    onChanged!(next);
  }
}

/// An [AnswerRail] that starts as a question. [value] is null until the learner sets one, so that
/// the starting position is never taken for an answer.
class AskRail extends StatelessWidget {
  const AskRail({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.start = 0,
    this.min = -20,
    this.max = 20,
  });
  final int? value;
  final int start, min, max;
  final String label;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AnswerRail(
        value: value ?? start,
        answered: value != null,
        min: min,
        max: max,
        label: label,
        onChanged: onChanged,
      ),
      if (value == null)
        ExcludeSemantics(
          child: Text(
            'Move the bead to your answer, or tap it for ${signed(start)}.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
    ],
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.onTable = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool onTable;

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      color: onTable ? c.onTable : Theme.of(context).colorScheme.primary,
      disabledColor: onTable ? c.onTableMuted.withValues(alpha: 0.5) : null,
      icon: Icon(icon),
    );
  }
}

class _RailInput extends StatefulWidget {
  const _RailInput({required this.rail, required this.onSet});
  final AnswerRail rail;
  final ValueChanged<int> onSet;
  @override
  State<_RailInput> createState() => _RailInputState();
}

class _RailInputState extends State<_RailInput> {
  bool _dragging = false, _focused = false;

  void _to(double x) {
    final rail = widget.rail;
    final inset = _Rail.beadWidth(context) / 2;
    final run = context.size!.width - 2 * inset;
    if (run <= 0) return;
    widget.onSet(
      rail.min + ((x - inset) / run * (rail.max - rail.min)).round(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rail = widget.rail;
    final locked = rail.onChanged == null;
    final v = rail.value;
    final canUp = !locked && v < rail.max, canDown = !locked && v > rail.min;
    return Semantics(
      container: true,
      slider: true,
      enabled: !locked,
      label: rail.label,
      value: rail.answered
          ? spokenSigned(v)
          : 'not answered. Double tap for ${spokenSigned(v)}',
      onTap: rail.answered || locked ? null : () => widget.onSet(v),
      increasedValue: canUp ? spokenSigned(v + 1) : null,
      decreasedValue: canDown ? spokenSigned(v - 1) : null,
      onIncrease: canUp ? () => widget.onSet(v + 1) : null,
      onDecrease: canDown ? () => widget.onSet(v - 1) : null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: !locked,
        onShowFocusHighlight: (f) => setState(() => _focused = f),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
        },
        actions: {
          _StepIntent: CallbackAction<_StepIntent>(
            onInvoke: (i) {
              widget.onSet(widget.rail.value + i.by);
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: locked ? null : (d) => _to(d.localPosition.dx),
          onHorizontalDragStart: locked
              ? null
              : (d) {
                  setState(() => _dragging = true);
                  _to(d.localPosition.dx);
                },
          onHorizontalDragUpdate: locked
              ? null
              : (d) => _to(d.localPosition.dx),
          onHorizontalDragEnd: locked
              ? null
              : (_) => setState(() => _dragging = false),
          onHorizontalDragCancel: locked
              ? null
              : () => setState(() => _dragging = false),
          child: Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: _Rail(
              value: v,
              min: rail.min,
              max: rail.max,
              onTable: rail.onTable,
              animate: !_dragging,
              focused: _focused,
              answered: rail.answered,
            ),
          ),
        ),
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.by);
  final int by;
}

/// Half-deck stepper. While [answered] is false it shows a question mark: a
/// button moves on from [decks], and a tap on the question mark takes it.
class DeckStepper extends StatefulWidget {
  const DeckStepper({
    super.key,
    required this.decks,
    required this.onChanged,
    this.min = 0.5,
    required this.max,
    this.label = 'Decks left',
    this.answered = true,
  });
  final double decks, min, max;
  final ValueChanged<double>? onChanged;
  final String label;
  final bool answered;

  @override
  State<DeckStepper> createState() => _DeckStepperState();
}

class _DeckStepperState extends State<DeckStepper> {
  /// What the hint under the buttons offers. Its place is kept once there is an
  /// answer, so that the buttons stay under the finger.
  double? _offered;

  @override
  void initState() {
    super.initState();
    _offer();
  }

  @override
  void didUpdateWidget(DeckStepper old) {
    super.didUpdateWidget(old);
    _offer();
  }

  void _offer() {
    if (!widget.answered) _offered = widget.decks;
  }

  @override
  Widget build(BuildContext context) {
    final DeckStepper(:decks, :min, :max, :onChanged, :label, :answered) =
        widget;
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    void set(double v) {
      Haptics.select(context);
      onChanged!(v.clamp(min, max).toDouble());
    }

    final ask = answered || onChanged == null ? null : () => set(decks);
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _StepButton(
          icon: Icons.remove,
          tooltip: '$label, half a deck less',
          onPressed: onChanged == null || decks <= min
              ? null
              : () => set(((decks * 2).ceil() - 1) / 2),
        ),
        Flexible(
          // The buttons keep the focus, so a new value has to be read out.
          child: Semantics(
            container: true,
            liveRegion: true,
            button: ask == null ? null : true,
            label: answered
                ? '$label, ${formatDecks(decks)}'
                : '$label, not answered. Double tap for ${formatDecks(decks)}',
            onTap: ask,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: ask,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 88, minHeight: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      answered ? formatDecks(decks) : '?',
                      style: text.headlineMedium!.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(label, textAlign: TextAlign.center, style: muted),
                  ],
                ),
              ),
            ),
          ),
        ),
        _StepButton(
          icon: Icons.add,
          tooltip: '$label, half a deck more',
          onPressed: onChanged == null || decks >= max
              ? null
              : () => set(((decks * 2).floor() + 1) / 2),
        ),
      ],
    );
    final offered = _offered;
    if (offered == null) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Visibility(
          visible: !answered,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: ExcludeSemantics(
            child: Text(
              'Set your answer with − and +, or tap the question mark for '
              '${formatDecks(offered)}.',
              textAlign: TextAlign.center,
              style: muted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Discard tray drawing. Semantics state the decks in the tray in words.
class DeckTray extends StatelessWidget {
  const DeckTray({
    super.key,
    required this.totalDecks,
    required this.decksInTray,
    this.labelled = true,
    this.onTable = false,
  });
  final int totalDecks;
  final double decksInTray;
  final bool labelled, onTable;

  /// To the nearest half: 'half a deck', '1 deck', '2 and a half decks'.
  static String spokenDecks(double decks) {
    final halves = (decks * 2).round();
    final whole = halves ~/ 2;
    return switch ((whole, halves.isOdd)) {
      (0, false) => 'no cards',
      (0, true) => 'half a deck',
      (1, false) => '1 deck',
      (_, true) => '$whole and a half decks',
      _ => '$whole decks',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = AceColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final style = Theme.of(context).textTheme.labelSmall!
        .copyWith(color: onTable ? c.onTableMuted : scheme.onSurfaceVariant);
    final gutter = labelled ? scaler.scale(12) + 8 : 0.0;
    // Half a label of room at each end so the first and last are not cut.
    final edge = labelled ? scaler.scale(16) / 2 : 1.0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Semantics(
        container: true,
        image: true,
        label:
            'Discard tray for ${spokenDecks(totalDecks.toDouble())}, '
            'about ${spokenDecks(decksInTray)} in the tray',
        excludeSemantics: true,
        child: CustomPaint(
          size: Size(96 + gutter, 144 + 2 * edge),
          painter: _TrayPainter(
            total: totalDecks,
            filled: decksInTray,
            labelled: labelled,
            gutter: gutter,
            edge: edge,
            style: style,
            scaler: scaler,
            line: onTable ? c.tableLine : scheme.outline,
            block: c.cardBack,
            blockLine: c.cardBackLine,
          ),
        ),
      ),
    );
  }
}

class _TrayPainter extends CustomPainter {
  _TrayPainter({
    required this.total,
    required this.filled,
    required this.labelled,
    required this.gutter,
    required this.edge,
    required this.style,
    required this.scaler,
    required this.line,
    required this.block,
    required this.blockLine,
  });
  final int total;
  final double filled, gutter, edge;
  final bool labelled;
  final TextStyle style;
  final TextScaler scaler;
  final Color line, block, blockLine;

  @override
  void paint(Canvas canvas, Size size) {
    final right = size.width - gutter;
    final bottom = size.height - edge, height = size.height - 2 * edge;
    final unit = height / total;
    final p = Paint()
      ..color = line
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    // Deck gridlines, then the stack over them.
    for (var d = 1; d < total; d++) {
      final y = bottom - d * unit;
      canvas.drawLine(Offset(4, y), Offset(right - 4, y), p);
    }
    final top = bottom - height * (filled / total).clamp(0, 1);
    final stack = Rect.fromLTRB(10, top, right - 10, bottom);
    if (stack.height > 0) {
      canvas.drawRect(stack, Paint()..color = block);
      final edges = Paint()
        ..color = blockLine.withValues(alpha: .3)
        ..strokeWidth = 1;
      for (var y = bottom - 4; y > top + 2; y -= 4) {
        canvas.drawLine(Offset(12, y), Offset(right - 12, y), edges);
      }
      canvas.drawRect(stack.deflate(.5), p..color = blockLine);
    }

    // Open-topped tray.
    canvas.drawPath(
      Path()
        ..moveTo(1.5, edge)
        ..lineTo(1.5, bottom)
        ..lineTo(right - 1.5, bottom)
        ..lineTo(right - 1.5, edge),
      p
        ..color = line
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    if (!labelled) return;
    final every = (scaler.scale(16) / unit).ceil();
    for (var d = 0; d <= total; d += every) {
      final tp = TextPainter(
        text: TextSpan(text: '$d', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      tp.paint(canvas, Offset(right + 6, bottom - d * unit - tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_TrayPainter o) =>
      o.total != total ||
      o.filled != filled ||
      o.labelled != labelled ||
      o.gutter != gutter ||
      o.edge != edge ||
      o.style != style ||
      o.scaler != scaler ||
      o.line != line ||
      o.block != block ||
      o.blockLine != blockLine;
}

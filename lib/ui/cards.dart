import 'dart:math' as math;

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/feedback.dart';
import 'package:ace_count/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Original card drawing. Four-colour suits come from SettingsScope.maybeOf.
/// card null or faceDown: the back. Turning a back over flips it. The card
/// keeps its shape inside tight constraints and shrinks if it does not fit.
class PlayingCardView extends StatelessWidget {
  const PlayingCardView({
    super.key,
    required this.card,
    required this.width,
    this.faceDown = false,
    this.tag,
    this.popTag = false,
    this.selected = false,
    this.onTap,
  });
  final PlayingCard? card;
  final double width;
  final bool faceDown, selected;
  final int? tag; // pill over the bottom edge
  final bool popTag; // for a value that answers a question
  final VoidCallback? onTap;

  /// Height over width. Below [compactBelow] the face has no pips.
  static const double aspect = 1.4, compactBelow = 76;

  /// Distance between overlapped cards that keeps the index readable.
  static double revealFor(double width) =>
      width * (width < compactBelow ? 0.52 : 0.30);

  @override
  Widget build(BuildContext context) {
    final shown = faceDown ? null : card;
    final tag = this.tag;
    Widget face = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        _FlipCard(card: shown, width: width),
        if (tag != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: -_tagOverhang,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: popTag ? _PopIn(child: TagPill(tag)) : TagPill(tag),
              ),
            ),
          ),
      ],
    );
    face = onTap == null
        ? _ring(context, visible: selected, child: face)
        : _TappableCard(
            width: width,
            selected: selected,
            onTap: onTap!,
            child: face,
          );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Semantics(
        container: true,
        image: true,
        button: onTap == null ? null : true,
        selected: selected || onTap != null ? selected : null,
        label: [
          shown?.spoken ?? 'Face-down card',
          if (tag != null) spokenSigned(tag),
        ].join(', '),
        onTap: onTap,
        excludeSemantics: true,
        child: face,
      ),
    );
  }

  static const _tagOverhang = 12.0;

  /// 3px ring with a 2px gap, painted outside the card so nothing moves.
  static Widget _ring(
    BuildContext context, {
    required bool visible,
    required Widget child,
  }) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (visible)
        Positioned.fill(
          left: -5,
          top: -5,
          right: -5,
          bottom: -5,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 3,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Grows into place once, when it first appears. Readable from the start.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = motionOf(context, Motion.bead);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.6, end: 1.0),
      duration: duration,
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

class _TappableCard extends StatefulWidget {
  const _TappableCard({
    required this.width,
    required this.selected,
    required this.onTap,
    required this.child,
  });
  final double width;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  @override
  State<_TappableCard> createState() => _TappableCardState();
}

class _TappableCardState extends State<_TappableCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    mouseCursor: SystemMouseCursors.click,
    onShowFocusHighlight: (v) => setState(() => _focused = v),
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onTap();
          return null;
        },
      ),
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: PlayingCardView._ring(
            context,
            visible: widget.selected || _focused,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

/// Draws the card and turns it over when a back becomes a face.
class _FlipCard extends StatefulWidget {
  const _FlipCard({required this.card, required this.width});
  final PlayingCard? card;
  final double width;
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(_FlipCard old) {
    super.didUpdateWidget(old);
    if (old.card == null && widget.card != null) {
      _turn.duration = motionOf(context, Motion.flip);
      _turn.forward(from: 0);
    } else if (widget.card == null) {
      _turn.value = 1; // never show a face that should be hidden
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colours = AceColors.of(context);
    final fourColour = SettingsScope.maybeOf(context)?.fourColourSuits ?? false;
    final family = DefaultTextStyle.of(context).style.fontFamily;
    final size = Size(widget.width, widget.width * PlayingCardView.aspect);
    return AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final t = _turn.value;
        final card = t < 0.5 ? null : widget.card;
        return Transform.scale(
          scaleX: t == 1 ? 1 : (1 - 2 * t).abs(),
          child: RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _CardPainter(card, colours, family, fourColour),
            ),
          ),
        );
      },
    );
  }
}

class _CardPainter extends CustomPainter {
  _CardPainter(this.card, this.c, this.family, this.fourColour);
  final PlayingCard? card;
  final AceColors c;
  final String? family;
  final bool fourColour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final card = this.card;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * 0.09),
    ).deflate(0.5);
    canvas.drawRRect(
      shape,
      Paint()..color = card == null ? c.cardBack : c.cardFace,
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = card == null ? c.cardBackLine : c.cardEdge,
    );
    if (card == null) return _back(canvas, w, h);

    final ink = Paint()
      ..color = switch (card.suit) {
        Suit.spades => c.cardInk,
        Suit.hearts => c.cardRose,
        Suit.diamonds => fourColour ? c.cardBlue : c.cardRose,
        Suit.clubs => fourColour ? c.cardTeal : c.cardInk,
      };
    void suit(Offset at, double s, {bool flip = false}) =>
        _suit(canvas, card.suit, at, s, ink, flip: flip);

    if (w < PlayingCardView.compactBelow) {
      _rank(canvas, card.rank, Offset(w * 0.07, w * 0.05), w * 0.44, ink.color);
      suit(Offset(w * 0.67, h - w * 0.35), w * 0.46);
      return;
    }
    for (final turned in [false, true]) {
      canvas.save();
      if (turned) {
        canvas.translate(w, h);
        canvas.rotate(math.pi);
      }
      _rank(
        canvas,
        card.rank,
        Offset(w * 0.135, w * 0.055),
        w * 0.20,
        ink.color,
        centred: true,
      );
      suit(Offset(w * 0.135, w * 0.345), w * 0.13);
      canvas.restore();
    }
    if (card.rank.isAce) {
      suit(Offset(w / 2, h / 2), w * 0.46);
    } else if (_pips[card.rank] case final pips?) {
      for (final p in pips) {
        suit(Offset(w * p.dx, h * p.dy), w * 0.155, flip: p.dy > 0.5);
      }
    } else {
      _court(canvas, card, w, h, ink);
    }
  }

  // Pip centres as fractions of width and height.
  static const _l = 0.375, _m = 0.5, _r = 0.625;
  static const _corners = [
    Offset(_l, .17),
    Offset(_r, .17),
    Offset(_l, .83),
    Offset(_r, .83),
  ];
  static const _sides = [Offset(_l, .5), Offset(_r, .5)];
  static const _tall = [
    Offset(_l, .15),
    Offset(_r, .15),
    Offset(_l, .383),
    Offset(_r, .383),
    Offset(_l, .617),
    Offset(_r, .617),
    Offset(_l, .85),
    Offset(_r, .85),
  ];
  static const _pips = <Rank, List<Offset>>{
    Rank.two: [Offset(_m, .17), Offset(_m, .83)],
    Rank.three: [Offset(_m, .17), Offset(_m, .5), Offset(_m, .83)],
    Rank.four: _corners,
    Rank.five: [..._corners, Offset(_m, .5)],
    Rank.six: [..._corners, ..._sides],
    Rank.seven: [..._corners, ..._sides, Offset(_m, .335)],
    Rank.eight: [..._corners, ..._sides, Offset(_m, .335), Offset(_m, .665)],
    Rank.nine: [..._tall, Offset(_m, .5)],
    Rank.ten: [..._tall, Offset(_m, .267), Offset(_m, .733)],
  };

  /// Courts are tally marks, not people: J one stroke, Q two, K three.
  void _court(Canvas canvas, PlayingCard card, double w, double h, Paint ink) {
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * .29, h * .14, w * .71, h * .86),
      Radius.circular(w * .05),
    );
    canvas.drawRRect(frame, Paint()..color = ink.color.withValues(alpha: 0.08));
    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, w * .012)
        ..color = ink.color,
    );
    _suit(canvas, card.suit, Offset(w * .5, h * .27), w * .22, ink);
    _suit(canvas, card.suit, Offset(w * .5, h * .73), w * .22, ink, flip: true);
    final n = switch (card.rank) {
      Rank.jack => 1,
      Rank.queen => 2,
      _ => 3,
    };
    final stroke = Paint()
      ..color = ink.color
      ..strokeWidth = w * .05
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final x = w * (.5 + (i - (n - 1) / 2) * .11);
      canvas.drawLine(
        Offset(x + w * .02, h * .43),
        Offset(x - w * .02, h * .57),
        stroke,
      );
    }
  }

  /// The back is a field of tally groups inside a hairline frame.
  void _back(Canvas canvas, double w, double h) {
    final line = Paint()
      ..color = c.cardBackLine.withValues(alpha: .55)
      ..strokeWidth = math.max(1, w * .018)
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * .09, w * .09, w * .91, h - w * .09),
        Radius.circular(w * .05),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, w * .012)
        ..color = c.cardBackLine,
    );
    const cols = 2, rows = 4;
    final cw = w * .66 / cols, ch = (h - w * .34) / rows;
    for (var r = 0; r < rows; r++) {
      for (var k = 0; k < cols; k++) {
        final o = Offset(w * .17 + cw * (k + .5), w * .17 + ch * (r + .5));
        for (var i = -1.5; i <= 1.5; i++) {
          canvas.drawLine(
            o + Offset(i * cw * .17, -ch * .27),
            o + Offset(i * cw * .17, ch * .27),
            line,
          );
        }
        canvas.drawLine(
          o + Offset(-cw * .38, ch * .2),
          o + Offset(cw * .38, -ch * .2),
          line,
        );
      }
    }
  }

  void _rank(
    Canvas canvas,
    Rank rank,
    Offset at,
    double fontSize,
    Color colour, {
    bool centred = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: rank.label,
        style: TextStyle(
          fontFamily: family,
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w700,
          letterSpacing: rank == Rank.ten ? -fontSize * .08 : 0,
          color: colour,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, centred ? at.translate(-tp.width / 2, 0) : at);
    tp.dispose();
  }

  void _suit(
    Canvas canvas,
    Suit suit,
    Offset centre,
    double s,
    Paint paint, {
    bool flip = false,
  }) {
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    if (flip) canvas.rotate(math.pi);
    canvas.scale(s);
    canvas.drawPath(_suitPath(suit), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.card != card ||
      old.fourColour != fourColour ||
      old.c != c ||
      old.family != family;
}

final _suitPaths = <Suit, Path>{};

/// Suit outline in a 1x1 box centred on the origin.
Path _suitPath(Suit suit) => _suitPaths.putIfAbsent(suit, () {
  final p = Path();
  void stem() {
    p.moveTo(0, .12);
    p.quadraticBezierTo(.02, .40, .17, .5);
    p.lineTo(-.17, .5);
    p.quadraticBezierTo(-.02, .40, 0, .12);
    p.close();
  }

  switch (suit) {
    case Suit.hearts:
      p.moveTo(0, .48);
      p.cubicTo(-.16, .28, -.5, .10, -.5, -.18);
      p.cubicTo(-.5, -.50, -.10, -.54, 0, -.24);
      p.cubicTo(.10, -.54, .5, -.50, .5, -.18);
      p.cubicTo(.5, .10, .16, .28, 0, .48);
      p.close();
    case Suit.diamonds:
      p.moveTo(0, -.5);
      p.quadraticBezierTo(.16, -.20, .39, 0);
      p.quadraticBezierTo(.16, .20, 0, .5);
      p.quadraticBezierTo(-.16, .20, -.39, 0);
      p.quadraticBezierTo(-.16, -.20, 0, -.5);
      p.close();
    case Suit.spades:
      p.moveTo(0, -.5);
      p.cubicTo(.14, -.28, .48, -.12, .48, .12);
      p.cubicTo(.48, .38, .12, .40, 0, .18);
      p.cubicTo(-.12, .40, -.48, .38, -.48, .12);
      p.cubicTo(-.48, -.12, -.14, -.28, 0, -.5);
      p.close();
      stem();
    case Suit.clubs:
      p.addOval(Rect.fromCircle(center: const Offset(0, -.27), radius: .23));
      p.addOval(Rect.fromCircle(center: const Offset(-.25, .09), radius: .23));
      p.addOval(Rect.fromCircle(center: const Offset(.25, .09), radius: .23));
      p.addRect(const Rect.fromLTRB(-.1, -.1, .1, .14));
      stem();
  }
  return p;
});

/// Slides and fades [child] in once, when it is first built. Shows it at once
/// when motion is reduced or [enabled] is false.
class DealIn extends StatefulWidget {
  const DealIn({
    super.key,
    required this.child,
    this.enabled = true,
    this.duration = Motion.deal,
  });
  final Widget child;
  final bool enabled;
  final Duration duration;
  @override
  State<DealIn> createState() => _DealInState();
}

class _DealInState extends State<DealIn> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        !widget.enabled || motionOf(context, widget.duration) == .zero;
    if (still) {
      _in.value = 1;
    } else if (!_started) {
      _in.duration = widget.duration;
      _in.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _in,
    child: widget.child,
    builder: (context, child) {
      final t = Curves.easeOutCubic.transform(_in.value);
      return Transform.translate(
        offset: Offset(24 * (1 - t), 0),
        child: Opacity(opacity: t, alwaysIncludeSemantics: true, child: child),
      );
    },
  );
}

/// The card a question is about. The next one slides in from the right while the
/// last one slides off to the left, and a wrong answer shakes it. Nothing waits
/// for this: a new card is never faded, so it can be read from its first frame.
class CardSwap extends StatefulWidget {
  const CardSwap({
    super.key,
    required this.question,
    required this.wrong,
    this.leaving = false,
    this.travel = 72,
    required this.child,
  });

  /// Another number for every question, also when the same card comes again.
  final int question;

  /// Wrong answers so far. The card shakes when this grows.
  final int wrong;

  /// The next question follows after [Motion.advance] of this. The card is off
  /// by then. It waits where it is while this is false again.
  final bool leaving;
  final double travel; // to either side
  final Widget child;

  @override
  State<CardSwap> createState() => _CardSwapState();
}

class _CardSwapState extends State<CardSwap> with TickerProviderStateMixin {
  static const _swing = 8.0;

  late final _in = AnimationController(
    vsync: this,
    duration: Motion.step,
    value: 1,
  );
  // Covers the whole pause, and moves only in the last part of it, so the
  // value on the card can be read first.
  late final _out = AnimationController(vsync: this, duration: Motion.advance);
  static const _outCurve = Interval(0.6, 1, curve: Curves.easeIn);
  late final _shake = AnimationController(
    vsync: this,
    duration: Motion.shake,
    value: 1,
  );
  (int, Widget)? _last; // the card before, while it slides off

  bool get _still => motionOf(context, Motion.step) == Duration.zero;

  @override
  void initState() {
    super.initState();
    _in.addStatusListener((status) {
      if (status.isCompleted && _last != null) setState(() => _last = null);
    });
  }

  @override
  void didUpdateWidget(CardSwap old) {
    super.didUpdateWidget(old);
    if (_still) {
      _last = null;
      _in.value = _shake.value = 1;
      _out.value = 0;
      return;
    }
    if (old.question != widget.question) {
      _last = old.leaving ? null : (old.question, old.child);
      _out.value = 0;
      _shake.value = 1;
      _in.forward(from: 0);
    } else if (widget.wrong > old.wrong) {
      _shake.forward(from: 0);
    }
    if (widget.leaving != old.leaving) {
      widget.leaving ? _out.forward() : _out.stop();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _out.dispose();
    _shake.dispose();
    super.dispose();
  }

  // Off to the left, fading: 0 in place, 1 gone.
  Widget _gone(double t, Widget child, {double fade = 1}) =>
      Transform.translate(
        offset: Offset(-widget.travel * t, 0),
        child: Opacity(
          opacity: math.max(0, 1 - t * fade),
          alwaysIncludeSemantics: true,
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_in, _out, _shake]),
    builder: (context, _) {
      final still = _still;
      final into = still ? 1.0 : Curves.easeOutCubic.transform(_in.value);
      final out = still ? 0.0 : _outCurve.transform(_out.value);
      final s = still ? 1.0 : _shake.value;
      final swing = _swing * math.sin(s * 6 * math.pi) * (1 - s);
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (_last case (final question, final card) when !still)
            Positioned.fill(
              key: ValueKey(question),
              child: ExcludeSemantics(
                child: IgnorePointer(
                  // Quickly, because the next card is already on top of it.
                  child: _gone(into, Center(child: card), fade: 2),
                ),
              ),
            ),
          Transform.translate(
            key: ValueKey(widget.question),
            offset: Offset(
              widget.travel * (1 - into) + (s == 1 ? 0 : swing),
              0,
            ),
            child: _gone(out, widget.child),
          ),
        ],
      );
    },
  );
}

/// Overlapping row that compresses, then wraps. One semantics node. Cards
/// added after the first build slide in; revealed hidden cards turn over.
class CardFan extends StatelessWidget {
  const CardFan({
    super.key,
    required this.cards,
    required this.width,
    this.hidden = 0,
    required this.semanticLabel,
    this.tags,
  });
  final List<PlayingCard> cards;
  final double width;
  final int hidden; // face-down cards after [cards]
  final String semanticLabel;
  final List<int>? tags;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticLabel,
    image: true,
    excludeSemantics: true,
    child: _FanBody(this),
  );
}

class _FanBody extends StatefulWidget {
  const _FanBody(this.fan);
  final CardFan fan;
  @override
  State<_FanBody> createState() => _FanBodyState();
}

class _FanBodyState extends State<_FanBody> {
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _settled = true);
  }

  @override
  Widget build(BuildContext context) {
    final fan = widget.fan;
    final n = fan.cards.length + fan.hidden;
    final w = fan.width;
    final tagged = fan.tags?.isNotEmpty ?? false;
    final speed = SettingsScope.maybeOf(context)?.table.dealSpeed ?? 1;
    final cardHeight = w * PlayingCardView.aspect;
    // The only index with two characters, on a card with another over it.
    final coversTen = fan.cards
        .take(math.max(0, n - 1))
        .any((c) => c.rank == Rank.ten);
    return LayoutBuilder(
      builder: (context, box) {
        final gap = w + 6;
        // Tags need the full width of a card; otherwise the index is enough.
        final wide = tagged || n <= 2 ? gap : PlayingCardView.revealFor(w);
        final least = tagged
            ? w * 0.75
            : w *
                  (w >= PlayingCardView.compactBelow
                      ? 0.24
                      : coversTen
                      ? 0.5
                      : 0.36);
        final room = math.max(0.0, box.maxWidth - w);
        var step = n > 1 ? math.min(wide, room / (n - 1)) : 0.0;
        var perRow = n;
        if (n > 1 && step < least) {
          final wrapped = tagged ? gap : PlayingCardView.revealFor(w);
          perRow = (room / wrapped).floor() + 1;
          step = wrapped;
        }
        final rows = n == 0 ? 1 : (n / perRow).ceil();
        final rowHeight = tagged ? cardHeight + 20 : cardHeight / 2;
        final columns = math.max(1, math.min(n, perRow));
        return Align(
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox(
            width: n == 0 ? 0 : w + step * (columns - 1),
            height:
                cardHeight +
                rowHeight * (rows - 1) +
                (tagged ? PlayingCardView._tagOverhang : 0),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < n; i++)
                  Positioned(
                    key: ValueKey(i),
                    left: step * (i % perRow),
                    top: rowHeight * (i ~/ perRow),
                    child: DealIn(
                      enabled: _settled,
                      duration: Motion.deal * (1 / speed),
                      child: PlayingCardView(
                        card: fan.cards.elementAtOrNull(i),
                        width: w,
                        tag: fan.tags?.elementAtOrNull(i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Wrapped small cards, each with an optional caption under it.
class CardStrip extends StatelessWidget {
  const CardStrip({
    super.key,
    required this.cards,
    this.captions = const [],
    this.width = 44,
  });
  final List<PlayingCard> cards;
  final List<String> captions;
  final double width;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.s,
    runSpacing: Space.s,
    children: [
      for (final (i, card) in cards.indexed)
        Semantics(
          container: true,
          image: true,
          label: [
            card.spoken,
            if (i < captions.length) spokenText(captions[i]),
          ].join(', '),
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlayingCardView(card: card, width: width),
              if (i < captions.length)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    captions[i],
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

/// '+1', '0' or '−1' in the plus, zero or minus colours.
class TagPill extends StatelessWidget {
  const TagPill(this.value, {super.key});
  final int value;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = AceColors.of(context).forValue(value);
    return Container(
      constraints: const BoxConstraints(minHeight: 28, minWidth: 36),
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: ink, width: 1.5),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          signed(value),
          semanticsLabel: spokenSigned(value),
          style: Theme.of(context).textTheme.titleSmall!.copyWith(
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

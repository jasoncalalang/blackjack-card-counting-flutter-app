import 'dart:async';
import 'dart:math' as math;

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// A low, a neutral and a high card are tagged one after another while the
/// rail follows the count back to zero. With reduced motion, only the end.
class CountDemo extends StatefulWidget {
  const CountDemo({super.key});

  @override
  State<CountDemo> createState() => _CountDemoState();
}

class _CountDemoState extends State<CountDemo> {
  static const _cards = [
    PlayingCard(Rank.five, Suit.hearts),
    PlayingCard(Rank.eight, Suit.clubs),
    PlayingCard(Rank.king, Suit.spades),
  ];
  static const _pause = Duration(milliseconds: 800);

  Timer? _timer;
  int? _tagged; // cards tagged so far; null until motion is known

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOf(context, _pause) == Duration.zero) {
      _timer?.cancel();
      _tagged = _cards.length;
    } else if (_tagged == null) {
      _tagged = 0;
      _timer = Timer.periodic(_pause, (timer) {
        setState(() => _tagged = _tagged! + 1);
        if (_tagged == _cards.length) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tags = [for (final c in _cards) CountingSystem.hiLo.tag(c.rank)];
    final tagged = _tagged!;
    final count = tags.take(tagged).fold(0, (sum, tag) => sum + tag);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(96.0, (box.maxWidth - 2 * Space.l) / 3);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: Space.l,
              children: [
                for (final (i, card) in _cards.indexed)
                  PlayingCardView(
                    card: card,
                    width: width,
                    tag: i < tagged ? tags[i] : null,
                  ),
              ],
            ),
            const SizedBox(height: Space.xxl),
            CountRail(value: count, label: 'Running count'),
          ],
        );
      },
    );
  }
}

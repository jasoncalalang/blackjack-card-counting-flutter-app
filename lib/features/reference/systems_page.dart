import 'dart:math' as math;

import 'package:ace_count/core/cards.dart';
import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/glossary.dart';
import 'package:ace_count/features/reference/reference_page.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Tags and facts for each counting system.
class SystemsPage extends StatelessWidget {
  const SystemsPage({super.key});

  static String _suits(CountingSystem system) => switch (system) {
    CountingSystem.hiLo =>
      'The best place to start. The lessons and the index plays use it.',
    CountingSystem.ko => 'For counting without a true count. The first value of the count depends on the number of decks.',
    CountingSystem.hiOptI => 'For players who know Hi-Lo and want better playing decisions. It ignores aces, so it says less about when to bet more.',
    CountingSystem.omegaII => 'For experienced counters. Two sizes of tag say more about the cards, and are easier to get wrong.',
    CountingSystem.zen => 'For experienced counters who want a two-size count that still includes the ace.',
  };

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final decks = settings.rules.decks;
    return ReferencePage(
      children: [
        InForce(
          text: 'You are using ${settings.system.label}',
          changes: 'counting system',
        ),
        const SizedBox(height: Space.s),
        for (final system in CountingSystem.values) ...[
          AcePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: Space.m,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SectionTitle(system.label),
                    if (system == settings.system) const _InUse(),
                  ],
                ),
                const SizedBox(height: Space.xs),
                Text(_suits(system)),
                const SizedBox(height: Space.m),
                _TagStrip(system: system),
                const SizedBox(height: Space.m),
                LabelValue(
                  'Type',
                  system.isBalanced ? 'Balanced' : 'Unbalanced',
                ),
                LabelValue('Level', '${system.level}'),
                LabelValue(
                  'A full deck adds up to',
                  signed(system.fullDeckSum),
                ),
                LabelValue(
                  decks == 1 ? 'Start for 1 deck' : 'Start for $decks decks',
                  signed(system.initialRunningCount(decks)),
                ),
                LabelValue('True count', system.usesTrueCount ? 'Yes' : 'No'),
              ],
            ),
          ),
          const SizedBox(height: Space.m),
        ],
        Text(
          'Level is the largest tag. A level 1 system only uses tags of one point.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _InUse extends StatelessWidget {
  const _InUse();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.primaryContainer,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.m,
          vertical: Space.xs,
        ),
        child: Text(
          'In use',
          style: Theme.of(context).textTheme.labelMedium!
              .copyWith(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}

/// All 13 ranks with their tag. One row when there is room, else two or more.
class _TagStrip extends StatelessWidget {
  const _TagStrip({required this.system});
  final CountingSystem system;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: [
      for (final tag in system.distinctTags.reversed)
        '${tagRanks(system, tag)}: ${spokenSigned(tag)}',
    ].join('. '),
    excludeSemantics: true,
    child: LayoutBuilder(
      builder: (context, box) {
        final least = math.max(
          36.0,
          MediaQuery.textScalerOf(context).scale(34),
        );
        final fit = (box.maxWidth / least).floor();
        final perRow = fit >= 13 ? 13 : fit.clamp(1, 7);
        return Wrap(
          runSpacing: Space.s,
          children: [
            for (final rank in Rank.values)
              SizedBox(
                width: (box.maxWidth / perRow).floorToDouble(),
                child: Column(
                  children: [
                    Text(
                      rank.label,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: Space.xs),
                    TagPill(system.tag(rank)),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

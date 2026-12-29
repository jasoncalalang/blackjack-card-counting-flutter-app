import 'package:ace_count/core/counting.dart';
import 'package:ace_count/core/rules.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/core/strategy/deviations.dart';
import 'package:ace_count/features/reference/cell_answer.dart';
import 'package:ace_count/features/reference/reference_page.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

enum _Filter {
  all('All', null),
  insurance('Insurance', null),
  stand('Stand', PlayerAction.stand),
  double('Double', PlayerAction.doubleDown),
  split('Split', PlayerAction.split),
  surrender('Surrender', PlayerAction.surrender);

  const _Filter(this.label, this.action);
  final String label;
  final PlayerAction? action;
}

/// The Illustrious 18 and Fab 4 for the rules in Settings.
class DeviationsPage extends StatefulWidget {
  const DeviationsPage({super.key});

  @override
  State<DeviationsPage> createState() => _DeviationsPageState();
}

class _DeviationsPageState extends State<DeviationsPage> {
  _Filter _filter = _Filter.all;

  List<Deviation> _shown(List<Deviation> plays) => [
    for (final d in plays)
      if (_filter == _Filter.all || d.atOrAbove == _filter.action) d,
  ];

  /// The basic play the index is compared with. Surrender is only on the
  /// table for the surrender list.
  static PlayerAction _basic(Deviation d, GameRules rules) {
    final hand = d.pair == null
        ? exampleHand(ChartTable.hard, d.total)
        : exampleHand(ChartTable.pair, d.pair!);
    final compared = rules.copyWith(
      lateSurrender: d.atOrAbove == PlayerAction.surrender,
    );
    return basicAction(
      hand.key,
      d.up,
      openingActions(hand, compared),
      compared,
    );
  }

  Widget _row(Deviation d, GameRules rules) {
    final h17 = rules.hitSoft17;
    final basic = _basic(d, rules).label;
    final s = d.indexS17, h = d.indexH17;
    return _PlayRow(
      hand: d.handLabel,
      rule: d.index(h17: h17) == null
          ? '$basic at any count. With ${h17 ? 'H17' : 'S17'} this is basic strategy.'
          : deviationRule(d, h17: h17),
      detail: [
        'Basic: ${basic.toLowerCase()}',
        if (s != h)
          'S17: ${s == null ? 'any count' : signed(s)}, H17: ${h == null ? 'any count' : signed(h)}',
      ].join('. '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final rules = settings.rules;
    final muted = Theme.of(context).textTheme.bodySmall!
        .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final insurance = _filter == _Filter.all || _filter == _Filter.insurance;
    final plays = _shown(illustrious18Plays);
    final surrenders = _shown(fab4);
    return ReferencePage(
      children: [
        InForce(
          text: rules.hitSoft17
              ? 'H17: the dealer hits soft 17'
              : 'S17: the dealer stands on soft 17',
          changes: 'table rules',
        ),
        const Text(
          'These numbers are Hi-Lo true counts, rounded down. Learn basic strategy first.',
        ),
        if (settings.system != CountingSystem.hiLo) ...[
          const SizedBox(height: Space.xs),
          Text(
            'You are using ${settings.system.label}. These numbers do not fit its count.',
          ),
        ],
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          children: [
            for (final f in _Filter.values)
              ChoiceChip(
                label: Text(f.label),
                selected: f == _filter,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        const SizedBox(height: Space.m),
        if (insurance || plays.isNotEmpty) ...[
          const SectionTitle('Illustrious 18'),
          if (insurance)
            _PlayRow(
              hand: 'Insurance',
              rule:
                  'Take it at true ${signed(insuranceIndex)} or higher. Below that, decline.',
              detail: 'Basic: decline',
            ),
          for (final d in plays) _row(d, rules),
          const SizedBox(height: Space.l),
        ],
        if (surrenders.isNotEmpty) ...[
          const SectionTitle('Fab 4 surrenders'),
          Text(
            rules.lateSurrender ? 'Decide on surrender before any other play.' : 'Your table rules do not offer surrender, so these do not apply now.',
          ),
          for (final d in surrenders) _row(d, rules),
          const SizedBox(height: Space.l),
        ],
        Text(
          'Index values are standard published figures. Sources vary by a point on a few hands.',
          style: muted,
        ),
      ],
    );
  }
}

class _PlayRow extends StatelessWidget {
  const _PlayRow({
    required this.hand,
    required this.rule,
    required this.detail,
  });
  final String hand, rule, detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hand,
                semanticsLabel: hand
                    .replaceAll(' vs ', ' against ')
                    .replaceAll(RegExp(r'\bA\b'), 'ace'),
                style: text.titleMedium,
              ),
              Text(rule, semanticsLabel: spokenText(rule)),
              Text(
                detail,
                semanticsLabel: spokenText(detail),
                style: text.bodySmall!.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

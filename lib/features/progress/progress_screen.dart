import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/core/strategy/charts.dart';
import 'package:ace_count/features/progress/drill_record.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/stores.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Table figures, drill results and hands to review. Nothing here scores days
/// in a row or winnings.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  void _drill(DrillArgs args) =>
      Navigator.of(context).pushNamed(AppRoutes.drill, arguments: args);

  @override
  Widget build(BuildContext context) {
    final stats = AppScope.of(context).stats;
    return DestinationScaffold(
      title: 'Progress',
      body: ListenableBuilder(
        listenable: stats,
        builder: (context, _) {
          final table = stats.table;
          final empty =
              table.rounds == 0 &&
              table.checks == 0 &&
              stats.history(limit: 1).isEmpty;
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.l),
            child: ContentWidth(
              child: empty
                  ? EmptyState(
                      message:
                          'No results yet. Finish a drill and it will show up '
                          'here.',
                      actionLabel: 'Try a drill',
                      onAction: () =>
                          _drill(const DrillArgs(DrillId.cardFlash)),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ..._table(table),
                        const SizedBox(height: Space.xl),
                        ..._drills(stats),
                        const SizedBox(height: Space.xl),
                        ..._review(stats),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _table(TableStats t) => [
    const SectionTitle('Practice table'),
    const SizedBox(height: Space.s),
    AcePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final figures = [
                _Figure('${t.hands}', 'Hands played'),
                _Figure(_share(t.correct, t.decisions), 'Decisions right'),
                _Figure(_share(t.checksExact, t.checks), 'Count checks exact'),
              ];
              if (largeText(context) || box.maxWidth < 280) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.m,
                  children: figures,
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.m,
                children: [for (final f in figures) Expanded(child: f)],
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: Space.m),
            child: Divider(),
          ),
          LabelValue('Decisions', _outOf(t.correct, t.decisions, 'right')),
          LabelValue('Count checks', _outOf(t.checksExact, t.checks, 'exact')),
          if (t.checksClose > 0)
            LabelValue('Count checks within 1', '${t.checksClose}'),
          LabelValue('Bets', _outOf(t.betsGood, t.bets, 'fit the count')),
          const SizedBox(height: Space.s),
          MergeSemantics(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Practice chips: ',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                ChipAmount(
                  t.bankroll,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            'Short-run results are mostly luck.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  ];

  static String _share(int good, int all) =>
      all == 0 ? '\u2013' : percent(good / all);

  static String _outOf(int good, int all, String what) =>
      all == 0 ? 'None yet' : '$good of $all $what';

  List<Widget> _drills(StatsStore stats) {
    final settings = SettingsScope.of(context);
    return [
      const SectionTitle('Drills'),
      const SizedBox(height: Space.xs),
      Text(
        'Counting drills show ${settings.system.label} results'
        '${settings.system.usesTrueCount ? '' : ', except true count, which '
                  'uses Hi-Lo'}. Strategy '
        'drills show results for your rules: ${settings.rules.summary}.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: Space.s),
      AcePanel(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, id) in DrillId.values.indexed) ...[
              if (i > 0) const Divider(),
              _DrillRow(
                DrillRecord.read(stats, settings, id),
                onTap: () => _drill(DrillArgs(id)),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _review(StatsStore stats) {
    final missed = stats.mostMissed(SettingsScope.of(context).rules.statKey);
    final text = Theme.of(context).textTheme;
    return [
      const SectionTitle('Hands to review'),
      const SizedBox(height: Space.s),
      if (missed.isEmpty)
        AcePanel(child: Text('No mistakes to review.', style: text.bodyLarge))
      else ...[
        AcePanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, r) in missed.indexed) ...[
                if (i > 0) const Divider(),
                ListTile(
                  title: Text(describeCellKey(r.cell)),
                  subtitle: Text(
                    'Missed ${r.wrong} of ${plural(r.right + r.wrong, 'time')}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      _drill(DrillArgs(DrillId.basicStrategy, focus: [r.cell])),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.m),
        FilledButton(
          onPressed: () => _drill(
            DrillArgs(
              DrillId.basicStrategy,
              focus: [for (final r in missed) r.cell],
            ),
          ),
          child: const Text('Practise these'),
        ),
      ],
    ];
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '$label, ${value == '\u2013' ? 'none yet' : value}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, maxLines: 1, style: text.displaySmall),
          ),
          Text(
            label,
            style: text.bodySmall!.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// One drill with its best, last and number of runs. The line appears once
/// there are enough runs, with the same facts in words under it.
class _DrillRow extends StatelessWidget {
  const _DrillRow(this.record, {required this.onTap});
  final DrillRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final trend = record.trend;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.l),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(record.id.title, style: text.titleMedium),
                      Text(
                        record.tried ? record.levelText : 'Not tried yet',
                        style: text.bodyMedium!.copyWith(color: muted),
                      ),
                      if (record.tried) ...[
                        const SizedBox(height: Space.xs),
                        if (record.bestText case final best?)
                          LabelValue('Best', best),
                        if (record.lastText case final last?)
                          LabelValue('Last', last),
                        LabelValue('Runs', '${record.runs.length}'),
                      ],
                      if (trend != null) ...[
                        const SizedBox(height: Space.s),
                        ExcludeSemantics(
                          child: Sparkline(
                            values: trend.values,
                            endLabel: trend.end,
                            semanticLabel: trend.summary,
                          ),
                        ),
                        Text(
                          trend.summary,
                          style: text.bodySmall!.copyWith(color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: Space.s),
                Icon(Icons.chevron_right, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

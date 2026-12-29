import 'package:ace_count/core/drills/drill_model.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/drills/drill_shell.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// The practice hub: the table, the drills, and counting a real deck.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  void _open(String route, [Object? arguments]) =>
      Navigator.of(context).pushNamed(route, arguments: arguments);

  @override
  Widget build(BuildContext context) => DestinationScaffold(
    title: 'Practice',
    body: SingleChildScrollView(
      child: ContentWidth(
        max: Space.listMax,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.m,
            children: [
              _table(context),
              const SizedBox(height: Space.s),
              const SectionTitle('Drills'),
              _drills(context),
              const SizedBox(height: Space.s),
              _counter(context),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _table(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AcePanel(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s,
        children: [
          Semantics(
            header: true,
            child: Text('Practice table', style: text.headlineMedium),
          ),
          Text('Play full hands and keep the count.', style: text.bodyLarge),
          const SizedBox(height: Space.xs),
          FilledButton(
            onPressed: () => _open(AppRoutes.table),
            child: const Text('Go to the table'),
          ),
          const SizedBox(height: Space.xs),
          Text('Or take it in stages', style: text.titleSmall),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final preset in TablePreset.values)
                if (preset != TablePreset.custom)
                  OutlinedButton(
                    onPressed: () => _open(AppRoutes.table, preset),
                    child: Text(preset.title),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _drills(BuildContext context) => ListenableBuilder(
    listenable: AppScope.of(context).stats,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 552 && !largeText(context) ? 2 : 1;
        const ids = DrillId.values;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.m,
          children: [
            for (var i = 0; i < ids.length; i += columns)
              if (columns == 1)
                _drill(context, ids[i])
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.m,
                    children: [
                      Expanded(child: _drill(context, ids[i])),
                      Expanded(child: _drill(context, ids[i + 1])),
                    ],
                  ),
                ),
          ],
        );
      },
    ),
  );

  Widget _drill(BuildContext context, DrillId id) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AcePanel(
          onTap: () => _open(AppRoutes.drill, DrillArgs(id)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(id.title, style: text.titleMedium),
                    Text(
                      id.trains,
                      style: text.bodyMedium!.copyWith(color: muted),
                    ),
                    const SizedBox(height: Space.xs),
                    Text(_record(context, id), style: text.labelMedium),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: muted),
            ],
          ),
        ),
      ),
    );
  }

  /// The best result at the highest level finished so far.
  String _record(BuildContext context, DrillId id) {
    final stats = AppScope.of(context).stats;
    for (final level in drillLevels[id]!.reversed) {
      final best = stats.best(id, variantOf(context, id, level), level.number);
      if (best != null) return 'Level ${level.number}: ${bestLabel(best)}';
    }
    final variants = {
      for (final level in drillLevels[id]!) variantOf(context, id, level),
    };
    final runs = [
      for (final r in stats.history(id: id, limit: 300))
        if (variants.contains(r.variant)) r,
    ];
    if (runs.isEmpty) {
      // The runs of a drill can all have left the history.
      final tried = variants.any(
        (v) => [
          0,
          for (final level in drillLevels[id]!) level.number,
        ].any((level) => stats.runs(id, v, level) > 0),
      );
      return tried ? 'No best result yet' : 'Not tried yet';
    }
    final full = runs.where((r) => r.completed);
    if (full.isEmpty) return 'No full run yet';
    // Level 0 is a review or the learner's own pace.
    if (full.every((r) => r.level == 0)) return 'No level finished yet';
    return id == DrillId.deckCountdown
        ? 'No exact count yet'
        : 'No right answers yet';
  }

  Widget _counter(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AcePanel(
          onTap: () => _open(AppRoutes.counter),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Space.xs,
                  children: [
                    Text('Count a real deck', style: text.titleMedium),
                    Text(
                      'Deal your own cards and check yourself. '
                      '${AppText.practiceOnly}',
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

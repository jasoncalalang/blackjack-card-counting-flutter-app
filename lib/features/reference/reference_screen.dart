import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/reference/deviations_page.dart';
import 'package:ace_count/features/reference/glossary_page.dart';
import 'package:ace_count/features/reference/strategy_page.dart';
import 'package:ace_count/features/reference/systems_page.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class ReferenceScreen extends StatefulWidget {
  const ReferenceScreen({super.key, this.args = const ReferenceArgs()});
  final ReferenceArgs args;

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen>
    with SingleTickerProviderStateMixin {
  static const _wide = 840.0;
  static const _titles = {
    ReferenceTab.strategy: 'Strategy',
    ReferenceTab.systems: 'Systems',
    ReferenceTab.deviations: 'Deviations',
    ReferenceTab.glossary: 'Glossary',
  };

  late final TabController _tabs = TabController(
    length: ReferenceTab.values.length,
    initialIndex: widget.args.tab.index,
    vsync: this,
  )..addListener(_changed);

  /// Keeps each page's state when the layout changes with the window.
  final _pagesKey = GlobalKey();
  late final Set<int> _opened = {_tabs.index};

  void _changed() => setState(() => _opened.add(_tabs.index));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Widget _page(ReferenceTab tab) => switch (tab) {
    ReferenceTab.strategy => StrategyPage(
      cell: widget.args.cell,
      rules: widget.args.rules,
    ),
    ReferenceTab.systems => const SystemsPage(),
    ReferenceTab.deviations => const DeviationsPage(),
    ReferenceTab.glossary => GlossaryPage(term: widget.args.term),
  };

  @override
  Widget build(BuildContext context) => DestinationScaffold(
    title: 'Reference',
    body: LayoutBuilder(
      builder: (context, box) {
        final pages = IndexedStack(
          key: _pagesKey,
          index: _tabs.index,
          sizing: StackFit.expand,
          children: [
            for (final tab in ReferenceTab.values)
              _opened.contains(tab.index)
                  ? _page(tab)
                  : const SizedBox.shrink(),
          ],
        );
        if (box.maxWidth >= _wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: box.maxWidth * 0.28,
                child: ListView(
                  primary: false,
                  children: [
                    for (final tab in ReferenceTab.values)
                      ListTile(
                        title: Text(_titles[tab]!),
                        selected: tab.index == _tabs.index,
                        selectedTileColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                        onTap: () => _tabs.index = tab.index,
                      ),
                  ],
                ),
              ),
              const VerticalDivider(),
              Expanded(child: pages),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final tab in ReferenceTab.values) Tab(text: _titles[tab]),
              ],
            ),
            Expanded(child: pages),
          ],
        );
      },
    ),
  );
}

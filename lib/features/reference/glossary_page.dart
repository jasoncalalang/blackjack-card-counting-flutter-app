import 'package:ace_count/core/glossary.dart';
import 'package:ace_count/features/reference/reference_page.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

class GlossaryPage extends StatefulWidget {
  const GlossaryPage({super.key, this.term});
  final String? term; // glossary id to open

  @override
  State<GlossaryPage> createState() => _GlossaryPageState();
}

class _GlossaryPageState extends State<GlossaryPage> {
  final _search = TextEditingController();
  final _opened = GlobalKey();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    if (widget.term != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _opened.currentContext;
        if (target != null) Scrollable.ensureVisible(target, alignment: 0.1);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _search.text.trim();
    final query = typed.toLowerCase();
    final found = [
      for (final e in glossary)
        if (e.term.toLowerCase().contains(query) ||
            e.definition.toLowerCase().contains(query))
          e,
    ];
    return ReferencePage(
      children: [
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Search terms',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: typed.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: _search.clear,
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: Space.m),
        if (found.isEmpty)
          Semantics(
            liveRegion: true,
            child: EmptyState(message: "No term matches '$typed'."),
          ),
        for (final e in found)
          KeyedSubtree(
            key: e.id == widget.term ? _opened : ValueKey(e.id),
            child: ExpansionTile(
              title: Text(e.term),
              initiallyExpanded: e.id == widget.term,
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: Space.l),
              expandedAlignment: Alignment.centerLeft,
              shape: const Border(),
              expansionAnimationStyle: AnimationStyle(
                duration: motionOf(context, Motion.step),
              ),
              children: [Text(e.definition)],
            ),
          ),
      ],
    );
  }
}

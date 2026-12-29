import 'package:ace_count/app/shell_notices.dart';
import 'package:ace_count/features/drills/practice_screen.dart';
import 'package:ace_count/features/learn/learn_screen.dart';
import 'package:ace_count/features/progress/progress_screen.dart';
import 'package:ace_count/features/reference/reference_screen.dart';
import 'package:material_ui/material_ui.dart';

/// The four destinations. Bottom bar under 600 wide, rail from 600, extended
/// from 1024. Storage notices sit under the page. A destination is built when
/// first opened, then kept.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialIndex = 0});
  final int initialIndex;

  static const learn = 0, practice = 1, reference = 2, progress = 3;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _destinations = [
    (Icons.school_outlined, 'Learn', LearnScreen()),
    (Icons.style_outlined, 'Practice', PracticeScreen()),
    (Icons.menu_book_outlined, 'Reference', ReferenceScreen()),
    (Icons.insights_outlined, 'Progress', ProgressScreen()),
  ];

  final _stackKey = GlobalKey();
  late int _index = widget.initialIndex;
  late final Set<int> _opened = {_index};

  void _select(int index) => setState(() {
    _index = index;
    _opened.add(index);
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 600;
      final stack = IndexedStack(
        key: _stackKey,
        index: _index,
        children: [
          for (final (i, d) in _destinations.indexed)
            _opened.contains(i) ? d.$3 : const SizedBox.shrink(),
        ],
      );
      if (!wide) {
        return Scaffold(
          body: ShellNotices(child: stack),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: [
              for (final (icon, label, _) in _destinations)
                NavigationDestination(icon: Icon(icon), label: label),
            ],
          ),
        );
      }
      final extended = box.maxWidth >= 1024;
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: NavigationRail(
                scrollable: true,
                extended: extended,
                labelType: extended ? null : NavigationRailLabelType.all,
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (final (icon, label, _) in _destinations)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      label: Text(label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: true,
                child: ShellNotices(child: stack),
              ),
            ),
          ],
        ),
      );
    },
  );
}

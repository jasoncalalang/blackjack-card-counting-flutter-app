import 'package:ace_count/core/app_settings.dart';
import 'package:ace_count/core/routes.dart';
import 'package:ace_count/features/onboarding/count_demo.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// First run: what counting is, where the learner starts, and where the app
/// may be used. The first two pages can be skipped, the last cannot.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final ValueChanged<StartPoint> onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = 3, _last = _pages - 1;

  int _page = 0;
  StartPoint _start = StartPoint.newcomer;

  void _go(int page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: _page == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _go(_page - 1);
        },
        child: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(context),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey(_page),
                      child: _content(context),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: box.maxHeight * 0.45,
                    ),
                    child: SingleChildScrollView(
                      primary: false,
                      padding: const EdgeInsets.symmetric(vertical: Space.m),
                      child: ContentWidth(
                        max: Space.proseMax,
                        child: _bottom(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Row(
      children: [
        const SizedBox(width: Space.xs),
        if (_page > 0)
          IconButton(
            tooltip: 'Back',
            onPressed: () => _go(_page - 1),
            icon: const BackButtonIcon(),
          )
        else
          const SizedBox(width: Space.m),
        const SizedBox(width: Space.xs),
        Expanded(
          child: Text(
            '${_page + 1} of $_pages',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        if (_page < _last)
          TextButton(onPressed: () => _go(_last), child: const Text('Skip')),
        const SizedBox(width: Space.s),
      ],
    ),
  );

  Widget _content(BuildContext context) => switch (_page) {
    0 => _intro(context),
    1 => _scrolling(context, _startChoice(context)),
    _ => _scrolling(context, _practiceOnly(context)),
  };

  Widget _scrolling(BuildContext context, List<Widget> children) =>
      SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: Space.l),
        child: ContentWidth(
          max: Space.proseMax,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );

  Widget _intro(BuildContext context) {
    final words = [
      const _PageTitle('Count cards. It is simpler than it looks.'),
      const SizedBox(height: Space.m),
      Text(
        'Three groups of cards, one running number.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        if (w < 480 || (w < 840 && w < box.maxHeight)) {
          return _scrolling(context, [
            const CountDemo(),
            const SizedBox(height: Space.xl),
            ...words,
          ]);
        }
        return Row(
          children: [
            Expanded(
              child: Center(child: _scrolling(context, const [CountDemo()])),
            ),
            Expanded(child: Center(child: _scrolling(context, words))),
          ],
        );
      },
    );
  }

  List<Widget> _startChoice(BuildContext context) => [
    const _PageTitle('Where are you starting?'),
    const SizedBox(height: Space.l),
    AcePanel(
      padding: EdgeInsets.zero,
      child: RadioGroup<StartPoint>(
        groupValue: _start,
        onChanged: (v) => setState(() => _start = v ?? _start),
        child: Column(
          children: [
            for (final (i, (value, title, detail)) in const [
              (
                StartPoint.newcomer,
                'New to blackjack',
                'Start with lesson 1, Why counting works.',
              ),
              (
                StartPoint.player,
                'I know blackjack, not counting',
                'Start with the lesson on card values.',
              ),
              (
                StartPoint.counter,
                'I already count',
                'Go straight to drills and the practice table.',
              ),
            ].indexed) ...[
              if (i > 0) const Divider(),
              RadioListTile<StartPoint>(
                value: value,
                title: Text(title),
                subtitle: Text(detail),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Space.s,
                  vertical: Space.xs,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    const SizedBox(height: Space.l),
    Text(
      'Every lesson and drill stays open to you, whatever you choose.',
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  ];

  List<Widget> _practiceOnly(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return [
      const _PageTitle('Practice here, not at the table.'),
      const SizedBox(height: Space.m),
      Text(AppText.legal, style: text.bodyLarge),
      const SizedBox(height: Space.l),
      Text(AppText.chips, style: text.bodyLarge),
    ];
  }

  Widget _bottom(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.xs,
    children: _page < _last
        ? [
            FilledButton(
              onPressed: () => _go(_page + 1),
              child: const Text('Continue'),
            ),
          ]
        : [
            FilledButton(
              onPressed: () => widget.onDone(_start),
              child: const Text('I understand'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.about),
              child: const Text('About gambling and help'),
            ),
          ],
  );
}

/// Page heading. A screen reader moves here when the page appears.
class _PageTitle extends StatefulWidget {
  const _PageTitle(this.text);
  final String text;

  @override
  State<_PageTitle> createState() => _PageTitleState();
}

class _PageTitleState extends State<_PageTitle> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !SemanticsBinding.instance.semanticsEnabled) return;
      context.findRenderObject()?.sendSemanticsEvent(
        const FocusSemanticEvent(),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(widget.text, style: Theme.of(context).textTheme.headlineLarge),
  );
}

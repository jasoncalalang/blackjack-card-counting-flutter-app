import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the app is for, the law, honest expectations, help and licences.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final body = Theme.of(context).textTheme.bodyLarge;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Space.l),
          child: ContentWidth(
            max: Space.proseMax,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Selectable, so the helpline can be copied.
                SelectionArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (title, paragraphs) in _sections) ...[
                        SectionTitle(title),
                        for (final p in paragraphs) ...[
                          const SizedBox(height: Space.s),
                          Text(p, style: body),
                        ],
                        const SizedBox(height: Space.xl),
                      ],
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'Ace Count',
                  ),
                  child: const Text('Open source licences'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _sections = [
    (
      'A practice tool',
      [
        'Ace Count teaches you to count cards at blackjack, then drills you '
            'until it feels easy.',
        AppText.practiceOnly,
      ],
    ),
    (
      'The law',
      [
        AppText.legal,
        'Laws differ from place to place. This app is not legal advice.',
      ],
    ),
    ('What counting can and cannot do', [AppText.edge]),
    ('Practice chips', [AppText.chips]),
    (
      'Responsible play',
      [
        'Only gamble with money you can afford to lose. Do not chase losses, '
            'and stop when it is no longer fun.',
        AppText.help,
      ],
    ),
    ('Privacy', [AppText.privacy]),
  ];
}

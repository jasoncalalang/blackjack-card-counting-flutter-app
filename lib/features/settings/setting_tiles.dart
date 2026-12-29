import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// A titled panel of settings with a hairline between rows.
class SettingGroup extends StatelessWidget {
  const SettingGroup({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        const SizedBox(height: Space.s),
        AcePanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const Divider(),
                child,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class Choice<T> {
  const Choice(this.value, this.label, [this.detail]);
  final T value;
  final String label;
  final String? detail; // what choosing it changes
}

/// Shows the current choice; a tap opens the full list with explanations.
class ChoiceTile<T extends Object> extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.note,
  });
  final String title;
  final T value;
  final List<Choice<T>> choices;
  final ValueChanged<T> onChanged;
  final String? note;

  Future<void> _open(BuildContext context) async {
    final chosen = await showAceSheet<T>(
      context,
      title: title,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text(note),
            ),
          RadioGroup<T>(
            groupValue: value,
            onChanged: (v) => Navigator.of(context).pop(v),
            child: Column(
              children: [
                for (final choice in choices)
                  RadioListTile<T>(
                    value: choice.value,
                    // A tap on the current choice closes the sheet too.
                    toggleable: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      choice.label,
                      semanticsLabel: spokenText(choice.label),
                    ),
                    subtitle: choice.detail == null
                        ? null
                        : Text(
                            choice.detail!,
                            semanticsLabel: spokenText(choice.detail!),
                          ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (chosen != null && chosen != value) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final current = choices.where((c) => c.value == value).firstOrNull;
    final summary = [current?.label, current?.detail].nonNulls.join('. ');
    return ListTile(
      title: Text(title),
      subtitle: Text(summary, semanticsLabel: spokenText(summary)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(context),
    );
  }
}

class ToggleTile extends StatelessWidget {
  const ToggleTile({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });
  final String title, detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(title),
    subtitle: Text(detail),
    value: value,
    onChanged: onChanged,
  );
}

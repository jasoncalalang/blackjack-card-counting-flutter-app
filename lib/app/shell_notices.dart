import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [child] with a notice under it when saved data could not be read, or
/// when the newest change could not be stored.
class ShellNotices extends StatefulWidget {
  const ShellNotices({super.key, required this.child});
  final Widget child;

  static const lostProgress =
      'We could not read your saved progress, so this starts fresh.';
  static const lostSettings =
      'We could not read your saved settings, so they are back to the '
      'defaults.';
  static const resultNotSaved = 'Your last result was not saved.';
  static const settingNotSaved = 'Your last settings change was not saved.';
  static const stillNotSaved =
      'Still not saved. Check that your phone has free space, then try again.';

  @override
  State<ShellNotices> createState() => _ShellNoticesState();
}

class _ShellNoticesState extends State<ShellNotices> {
  /// Services whose recovery notice has been closed. It shows once per launch,
  /// even if the shell is built again.
  static final _seen = Expando<bool>();

  final _childKey = GlobalKey();
  late final AppServices _services = AppScope.of(context);
  late final Listenable _failures = Listenable.merge([
    _services.settings.saveFailed,
    _services.progress.saveFailed,
    _services.stats.saveFailed,
  ]);
  bool _retrying = false, _retryFailed = false;

  bool get _resultFailed =>
      _services.progress.saveFailed.value || _services.stats.saveFailed.value;
  bool get _failed => _resultFailed || _services.settings.saveFailed.value;

  Future<void> _retry() async {
    if (_retrying) return;
    _retrying = true;
    await Future.wait([
      if (_services.settings.saveFailed.value) _services.settings.retrySave(),
      if (_services.progress.saveFailed.value) _services.progress.retrySave(),
      if (_services.stats.saveFailed.value) _services.stats.retrySave(),
    ]);
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _retryFailed = _failed;
    });
  }

  NoticeBar? _notice() {
    if (_failed) {
      return NoticeBar(
        message: _retryFailed
            ? ShellNotices.stillNotSaved
            : _resultFailed
            ? ShellNotices.resultNotSaved
            : ShellNotices.settingNotSaved,
        actionLabel: 'Retry',
        onAction: _retry,
      );
    }
    _retryFailed = false;
    if (!_services.recovered || _seen[_services] == true) return null;
    return NoticeBar(
      message: _services.progress.recovered || _services.stats.recovered
          ? ShellNotices.lostProgress
          : ShellNotices.lostSettings,
      actionLabel: 'Close',
      onAction: () => setState(() => _seen[_services] = true),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _failures,
    builder: (context, _) {
      final notice = _notice();
      final child = KeyedSubtree(key: _childKey, child: widget.child);
      if (notice == null) return child;
      return LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: child,
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.45),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  primary: false,
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    explicitChildNodes: true,
                    child: notice,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

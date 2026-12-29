import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How long new controls ignore touch, so that the second half of a double tap
/// cannot use what has just taken their place.
const settleTime = Duration(milliseconds: 350);

/// Swallows touches on [child] for [settleTime] after [token] changes, and
/// after it first appears when [fromStart] is set. Screen readers and keys are
/// not held up.
class TapGuard extends StatefulWidget {
  const TapGuard({
    super.key,
    this.token,
    this.fromStart = false,
    required this.child,
  });

  /// Changes whenever the controls do something else.
  final Object? token;
  final bool fromStart;
  final Widget child;

  @override
  State<TapGuard> createState() => _TapGuardState();
}

class _TapGuardState extends State<TapGuard> {
  Timer? _settling;
  bool get _ignoring => _settling?.isActive ?? false;

  @override
  void initState() {
    super.initState();
    if (widget.fromStart) _settle();
  }

  @override
  void didUpdateWidget(TapGuard old) {
    super.didUpdateWidget(old);
    if (old.token != widget.token) _settle();
  }

  void _settle() {
    _settling?.cancel();
    _settling = Timer(settleTime, () {});
  }

  @override
  void dispose() {
    _settling?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Swallow(when: () => _ignoring, child: widget.child);
}

class _Swallow extends SingleChildRenderObjectWidget {
  const _Swallow({required this.when, required super.child});
  final bool Function() when;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSwallow(when);

  @override
  void updateRenderObject(BuildContext context, _RenderSwallow object) =>
      object.when = when;
}

class _RenderSwallow extends RenderProxyBox {
  _RenderSwallow(this.when);
  bool Function() when;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!when() || !size.contains(position)) {
      return super.hitTest(result, position: position);
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

/// For a sheet or dialog that has just opened: neither its controls nor a tap
/// beside it do anything until it has settled.
class OpeningGuard extends StatefulWidget {
  const OpeningGuard({super.key, required this.child});
  final Widget child;

  @override
  State<OpeningGuard> createState() => _OpeningGuardState();
}

class _OpeningGuardState extends State<OpeningGuard> {
  bool _settled = false;
  late final Timer _settling = Timer(
    settleTime,
    () => setState(() => _settled = true),
  );

  @override
  void initState() {
    super.initState();
    _settling; // starts it
  }

  @override
  void dispose() {
    _settling.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: _settled,
    child: TapGuard(fromStart: true, child: widget.child),
  );
}

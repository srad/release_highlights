import 'dart:async';

import 'package:flutter/widgets.dart';

import 'release_highlights.dart';

/// Calls [ReleaseHighlights.showIfUpdated] once, after [child] first appears.
///
/// Wrap your home screen in it. It needs a [Navigator] above it, so it can't
/// go around the app widget itself.
class ReleaseHighlightsGate extends StatefulWidget {
  /// Creates a gate around [child].
  const ReleaseHighlightsGate({
    super.key,
    required this.highlights,
    required this.child,
  });

  /// What to show.
  final ReleaseHighlights highlights;

  /// The screen to show the highlights over.
  final Widget child;

  @override
  State<ReleaseHighlightsGate> createState() => _ReleaseHighlightsGateState();
}

class _ReleaseHighlightsGateState extends State<ReleaseHighlightsGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.highlights.showIfUpdated(context));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

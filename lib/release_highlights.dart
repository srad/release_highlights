/// Shows users what changed since the version they last used, read from the
/// app's own changelog.
///
/// Start with [ReleaseHighlights].
library;

export 'src/changelog.dart' show Changelog, Release, ReleaseSection;
export 'src/highlights_gate.dart';
export 'src/highlights_keys.dart';
export 'src/highlights_labels.dart';
export 'src/release_highlights.dart';
export 'src/seen_version_store.dart';

import 'package:flutter/foundation.dart';

/// Keys of the widgets on screen, so your tests don't depend on their texts.
abstract final class ReleaseHighlightsKeys {
  /// The button that closes the highlights after an update.
  static const Key continueButton = Key('release_highlights.continue');

  /// The button that closes the history.
  static const Key closeButton = Key('release_highlights.close');

  /// The button that loads the history again after an error.
  static const Key retryButton = Key('release_highlights.retry');

  /// The list of releases.
  static const Key releaseList = Key('release_highlights.releases');
}

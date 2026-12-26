/// The texts around the release notes. Defaults to English.
class ReleaseHighlightsLabels {
  /// Creates labels, falling back to English for those left out.
  const ReleaseHighlightsLabels({
    this.title = "What's new",
    this.historyTitle = 'Version history',
    this.continueButton = 'Continue',
    this.releaseTitle = _releaseTitle,
    this.noReleases = 'No release notes yet.',
    this.loadError = "The release notes couldn't be loaded.",
    this.retryButton = 'Try again',
  });

  static String _releaseTitle(String version) => 'Version $version';

  /// The title shown after an update.
  final String title;

  /// The title of the full history.
  final String historyTitle;

  /// The button that closes the highlights.
  final String continueButton;

  /// Builds the heading above each release from its version.
  final String Function(String version) releaseTitle;

  /// Shown when the history is empty.
  final String noReleases;

  /// Shown when the history can't be loaded.
  final String loadError;

  /// The button that loads the history again.
  final String retryButton;
}

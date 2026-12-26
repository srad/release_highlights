import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'app_version.dart';
import 'changelog.dart';
import 'highlights_labels.dart';
import 'presentation.dart';
import 'seen_version_store.dart';

/// Loads the changelog's Markdown for a language.
typedef ReleaseNotesLoader = Future<String> Function(Locale locale);

/// Shows users what changed since the version they last used.
///
/// Create one, keep it, and call [showIfUpdated] when your home screen
/// appears, or wrap that screen in a `ReleaseHighlightsGate`:
///
/// ```dart
/// final highlights = ReleaseHighlights(currentVersion: '1.4.0');
///
/// await highlights.showIfUpdated(context);
/// ```
///
/// For your own UI, use [loadUnseen] and [markSeen] instead.
class ReleaseHighlights {
  /// Creates highlights for the installed [currentVersion].
  ReleaseHighlights({
    required this.currentVersion,
    this.assetPath = 'CHANGELOG.md',
    this.loadNotes,
    this.releaseHeading,
    this.sectionFilter,
    this.previousVersion,
    this.store = const PreferencesSeenVersionStore(),
    this.labels,
    this.theme,
    this.onTapLink,
    this.onError,
  });

  /// The installed version, such as `PackageInfo.version` from
  /// `package_info_plus`. Build metadata (`+42`) is ignored.
  final String currentVersion;

  /// The changelog asset. It must be listed under `assets` in `pubspec.yaml`.
  final String assetPath;

  /// Loads the changelog from somewhere else, or per language. Replaces
  /// [assetPath].
  final ReleaseNotesLoader? loadNotes;

  /// Recognises release headings that [Changelog.parse] doesn't. Its first
  /// group must be the version.
  final RegExp? releaseHeading;

  /// Chooses which parts of each release users see. Shows everything if null.
  ///
  /// Releases left without notes aren't shown.
  final bool Function(ReleaseSection section)? sectionFilter;

  /// Tells existing users from new ones when nothing is stored yet.
  ///
  /// The first time your app ships with this package, everyone looks like a
  /// new install, and new installs see no highlights. Return the version an
  /// existing user had before, or null for a new user.
  final Future<String?> Function()? previousVersion;

  /// Where the last seen version is kept.
  final SeenVersionStore store;

  /// Builds the texts around the notes. English if null.
  final ReleaseHighlightsLabels Function(BuildContext context)? labels;

  /// Builds the theme. Uses the app's own theme if null.
  ///
  /// In apps that still import `package:flutter/material.dart` that is a theme
  /// with the same brightness and primary color, because this package can't
  /// read theirs.
  final ThemeData Function(BuildContext context)? theme;

  /// Called when the user taps a link. Links are plain text if null.
  final void Function(Uri uri)? onTapLink;

  /// Called when [showIfUpdated] or [showHistory] can't read the notes or the
  /// last seen version. Reports to [FlutterError] if null.
  final void Function(Object error, StackTrace stackTrace)? onError;

  Future<bool>? _showing;
  Future<void>? _showingHistory;

  /// Shows every release since the last seen version, if there are any.
  ///
  /// The version is marked as seen once the user closes the highlights, so
  /// they come back if the app is closed first. New installs see nothing.
  /// Failing to load the notes never throws; see [onError].
  ///
  /// Returns whether something was shown, after it is closed. Calling this
  /// again in the meantime doesn't open it twice.
  Future<bool> showIfUpdated(BuildContext context) =>
      _showing ??= _showIfUpdated(context).whenComplete(() => _showing = null);

  Future<bool> _showIfUpdated(BuildContext context) async {
    final List<Release> releases;
    try {
      releases = await _loadUnseen(
        locale: _localeOf(context),
        markIfEmpty: true,
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
    if (releases.isEmpty || !context.mounted) return false;

    await presentHighlights(
      context: context,
      theme: theme,
      builder: (context, isDialog) => UnseenReleasesScreen(
        releases: releases,
        labels: _labelsOf(context),
        onTapLink: onTapLink,
        isDialog: isDialog,
      ),
    );
    try {
      await markSeen();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    return true;
  }

  /// Shows the notes of every release up to the installed version, for
  /// example from an "About" screen. Doesn't change what counts as seen.
  ///
  /// Calling this again while it is open doesn't open it twice.
  Future<void> showHistory(BuildContext context) =>
      _showingHistory ??= _showHistory(context)
          .whenComplete(() => _showingHistory = null);

  Future<void> _showHistory(BuildContext context) {
    final locale = _localeOf(context);
    return presentHighlights(
      context: context,
      theme: theme,
      builder: (context, isDialog) => ReleaseHistoryScreen(
        load: () async {
          try {
            return await loadHistory(locale: locale);
          } catch (error, stackTrace) {
            _report(error, stackTrace);
            rethrow;
          }
        },
        labels: _labelsOf(context),
        onTapLink: onTapLink,
        isDialog: isDialog,
      ),
    );
  }

  /// Loads the releases the user hasn't seen, newest first.
  ///
  /// Empty for a new install, which is then remembered as up to date.
  Future<List<Release>> loadUnseen({required Locale locale}) =>
      _loadUnseen(locale: locale, markIfEmpty: false);

  Future<List<Release>> _loadUnseen({
    required Locale locale,
    required bool markIfEmpty,
  }) async {
    final current = AppVersion.parse(currentVersion);
    final stored = await store.read();
    var seen = stored == null ? null : AppVersion.tryParse(stored);
    String seenText;
    if (seen == null) {
      final candidate = await previousVersion?.call();
      final parsed = candidate == null ? null : AppVersion.tryParse(candidate);
      if (candidate != null && parsed == null && kDebugMode) {
        debugPrint(
          'release_highlights: previousVersion returned "$candidate", '
          "which isn't a version.",
        );
      }
      seenText = parsed != null ? candidate! : currentVersion;
      seen = parsed ?? current;
      await store.write(seenText);
    } else {
      seenText = stored!;
    }
    if (seen.compareTo(current) >= 0) return const [];
    final releases = await _load(locale: locale, after: seenText);
    if (releases.isEmpty && markIfEmpty) await markSeen();
    return releases;
  }

  /// Loads every release up to the installed version, newest first.
  Future<List<Release>> loadHistory({required Locale locale}) =>
      _load(locale: locale);

  /// Remembers the installed version as seen.
  ///
  /// Keeps a newer stored version, so going back to an older build and
  /// updating again doesn't repeat old notes.
  Future<void> markSeen() async {
    final stored = await store.read();
    final seen = stored == null ? null : AppVersion.tryParse(stored);
    final current = AppVersion.parse(currentVersion);
    if (seen != null && seen.compareTo(current) >= 0) return;
    await store.write(currentVersion);
  }

  Future<String> _loadAsset() async {
    // Not loadString, which hangs in widget tests: with files over 50 KB, and
    // because of its cache also from the second test on.
    final bytes = await rootBundle.load(assetPath);
    return utf8.decode(Uint8List.sublistView(bytes));
  }

  Future<List<Release>> _load({required Locale locale, String? after}) async {
    final markdown = await (loadNotes?.call(locale) ?? _loadAsset());
    final changelog = Changelog.parse(markdown, releaseHeading: releaseHeading);
    if (kDebugMode && changelog.releases.isEmpty) {
      debugPrint(
        'release_highlights: The changelog has no headings that start with a '
        'version, such as "## 1.4.0". See Changelog.parse for the formats, or '
        'pass a releaseHeading pattern.',
      );
    }
    final filter = sectionFilter;
    return [
      for (final release in changelog.upTo(currentVersion, after: after))
        if (filter == null) release else release.whereSections(filter),
    ].where((release) => !release.isEmpty).toList();
  }

  ReleaseHighlightsLabels _labelsOf(BuildContext context) =>
      labels?.call(context) ?? const ReleaseHighlightsLabels();

  static Locale _localeOf(BuildContext context) =>
      Localizations.maybeLocaleOf(context) ??
      PlatformDispatcher.instance.locale;

  void _report(Object error, StackTrace stackTrace) {
    final onError = this.onError;
    if (onError != null) return onError(error, stackTrace);
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'release_highlights',
        context: ErrorDescription('while loading the release notes'),
      ),
    );
  }
}

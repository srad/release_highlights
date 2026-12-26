import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'changelog.dart';
import 'highlights_keys.dart';
import 'highlights_labels.dart';

/// Opens a full page, or a dialog where there's room for one.
Future<void> presentHighlights({
  required BuildContext context,
  required ThemeData Function(BuildContext context)? theme,
  required Widget Function(BuildContext context, bool isDialog) builder,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  // A phone in landscape is wide enough for a dialog, but not tall enough.
  final size = MediaQuery.sizeOf(context);
  final isDialog = size.width >= 600 && size.height >= 480;
  final content = themes.wrap(
    _MaterialScope(
      theme: theme,
      child: Builder(builder: (context) => builder(context, isDialog)),
    ),
  );

  if (!isDialog) {
    return navigator.push(
      MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => content),
    );
  }
  // Not showDialog, which fails without this library's localizations.
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: _barrierLabel(context),
    pageBuilder: (_, _, _) => SafeArea(child: content),
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

String _barrierLabel(BuildContext context) {
  final existing = Localizations.of<MaterialLocalizations>(
    context,
    MaterialLocalizations,
  );
  if (existing != null) return existing.modalBarrierDismissLabel;
  final locale = Localizations.maybeLocaleOf(context);
  if (locale != null &&
      GlobalMaterialLocalizations.delegate.isSupported(locale)) {
    MaterialLocalizations? loaded;
    unawaited(
      GlobalMaterialLocalizations.delegate
          .load(locale)
          .then((value) => loaded = value),
    );
    if (loaded != null) return loaded!.modalBarrierDismissLabel;
  }
  return const DefaultMaterialLocalizations().modalBarrierDismissLabel;
}

/// Makes `material_ui` widgets work in any app.
///
/// Apps that still use `package:flutter/material.dart` have a different theme
/// and different localizations, and most `material_ui` widgets throw when
/// they find no localizations of their own.
class _MaterialScope extends StatelessWidget {
  const _MaterialScope({required this.theme, required this.child});

  final ThemeData Function(BuildContext context)? theme;
  final Widget child;

  /// A theme like that of an app on another UI library, whose theme can't be
  /// read here.
  static ThemeData? _similarTheme(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<Theme>() != null) return null;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    // Not from [context], which may be in a toolbar with colors of its own.
    final app = Navigator.of(context, rootNavigator: true).context;
    final iconColor = app
        .getInheritedWidgetOfExactType<IconTheme>()
        ?.data
        .resolve(context)
        .color;
    final primary = app
        .getInheritedWidgetOfExactType<DefaultSelectionStyle>()
        ?.cursorColor;
    final textStyle = app
        .getInheritedWidgetOfExactType<DefaultTextStyle>()
        ?.style;
    // Cupertino apps use the primary color for both icons and cursor, and put
    // the label color in DefaultTextStyle (whereas legacy MaterialApp sets a
    // double-underlined fallback error text style there).
    final foreground = iconColor != null && iconColor != primary
        ? iconColor
        : textStyle?.decorationStyle == TextDecorationStyle.double
        ? iconColor
        : textStyle?.color;
    final brightness = foreground != null
        ? ThemeData.estimateBrightnessForColor(foreground) == Brightness.dark
              ? Brightness.light
              : Brightness.dark
        : platformBrightness;
    return ThemeData(colorSchemeSeed: primary, brightness: brightness);
  }

  @override
  Widget build(BuildContext context) {
    final theme = this.theme?.call(context) ?? _similarTheme(context);
    final themed = theme == null ? child : Theme(data: theme, child: child);
    final localizations = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    if (localizations != null) return themed;
    return Localizations.override(
      context: context,
      delegates: const [
        GlobalMaterialLocalizations.delegate,
        _EnglishMaterialLocalizationsDelegate(),
      ],
      child: themed,
    );
  }
}

/// Covers languages that Flutter has no translations for. The built-in
/// English delegate can't, because it only accepts English locales.
class _EnglishMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _EnglishMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const DefaultMaterialLocalizations());

  @override
  bool shouldReload(_EnglishMaterialLocalizationsDelegate old) => false;
}

/// What the user missed, with a button to continue.
class UnseenReleasesScreen extends StatelessWidget {
  /// Creates the screen.
  const UnseenReleasesScreen({
    super.key,
    required this.releases,
    required this.labels,
    required this.onTapLink,
    required this.isDialog,
  });

  /// The releases to show.
  final List<Release> releases;

  /// The texts around the notes.
  final ReleaseHighlightsLabels labels;

  /// Called when the user taps a link.
  final void Function(Uri uri)? onTapLink;

  /// Whether this is in a dialog rather than on a page.
  final bool isDialog;

  @override
  Widget build(BuildContext context) => _Frame(
    title: labels.title,
    isDialog: isDialog,
    footer: FilledButton(
      key: ReleaseHighlightsKeys.continueButton,
      style: _buttonStyle(context),
      onPressed: () => Navigator.of(context).pop(),
      child: Text(labels.continueButton, textAlign: TextAlign.center),
    ),
    child: _ReleaseList(
      releases: releases,
      labels: labels,
      onTapLink: onTapLink,
      isDialog: isDialog,
    ),
  );

  /// Taller on taller phones. Whatever the app's button theme sets wins.
  ButtonStyle _buttonStyle(BuildContext context) {
    final height = isDialog
        ? 48.0
        : clampDouble(MediaQuery.sizeOf(context).height * 0.07, 48, 64);
    final style = FilledButton.styleFrom(
      minimumSize: Size(64, height),
      textStyle: Theme.of(context).textTheme.titleMedium,
    );
    return FilledButtonTheme.of(context).style?.merge(style) ?? style;
  }
}

/// Every release so far.
class ReleaseHistoryScreen extends StatefulWidget {
  /// Creates the screen.
  const ReleaseHistoryScreen({
    super.key,
    required this.load,
    required this.labels,
    required this.onTapLink,
    required this.isDialog,
  });

  /// Loads the releases.
  final Future<List<Release>> Function() load;

  /// The texts around the notes.
  final ReleaseHighlightsLabels labels;

  /// Called when the user taps a link.
  final void Function(Uri uri)? onTapLink;

  /// Whether this is in a dialog rather than on a page.
  final bool isDialog;

  @override
  State<ReleaseHistoryScreen> createState() => _ReleaseHistoryScreenState();
}

class _ReleaseHistoryScreenState extends State<ReleaseHistoryScreen> {
  late Future<List<Release>> _releases = widget.load();

  void _retry() => setState(() {
    _releases = widget.load();
  });

  @override
  Widget build(BuildContext context) => _Frame(
    title: widget.labels.historyTitle,
    isDialog: widget.isDialog,
    child: FutureBuilder(
      future: _releases,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _Message(
            isDialog: widget.isDialog,
            child: const CircularProgressIndicator(),
          );
        }
        if (snapshot.hasError) {
          return _Message(
            isDialog: widget.isDialog,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                Text(widget.labels.loadError, textAlign: TextAlign.center),
                OutlinedButton(
                  key: ReleaseHighlightsKeys.retryButton,
                  onPressed: _retry,
                  child: Text(widget.labels.retryButton),
                ),
              ],
            ),
          );
        }
        final releases = snapshot.requireData;
        if (releases.isEmpty) {
          return _Message(
            isDialog: widget.isDialog,
            child: Text(widget.labels.noReleases, textAlign: TextAlign.center),
          );
        }
        return _ReleaseList(
          releases: releases,
          labels: widget.labels,
          onTapLink: widget.onTapLink,
          isDialog: widget.isDialog,
        );
      },
    ),
  );
}

/// The space beside the content, lined up with the title.
double _marginOf({required bool isDialog}) => isDialog ? 24 : 16;

/// The title and the button around the content.
///
/// With a [footer] that is the way out; without one there's a close button.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.isDialog,
    this.footer,
    required this.child,
  });

  final String title;
  final bool isDialog;
  final Widget? footer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    final margin = _marginOf(isDialog: isDialog);
    final closeButton = footer == null
        ? const CloseButton(key: ReleaseHighlightsKeys.closeButton)
        : null;
    final bottom = footer == null
        ? null
        : Padding(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 16),
            child: SizedBox(width: double.infinity, child: footer),
          );

    if (!isDialog) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: closeButton,
          title: Text(title),
        ),
        // The list makes room for the bottom itself, to scroll below it.
        body: SafeArea(top: false, bottom: false, child: child),
        bottomNavigationBar: bottom == null ? null : SafeArea(child: bottom),
      );
    }
    return Dialog(
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(
        minWidth: 280,
        maxWidth: 560,
        maxHeight: 640,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    container: true,
                    header: true,
                    // Announces the dialog. iOS reads the title anyway.
                    namesRoute: defaultTargetPlatform != TargetPlatform.iOS,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ),
                ?closeButton,
              ],
            ),
          ),
          Flexible(child: child),
          ?bottom,
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.isDialog, required this.child});

  final bool isDialog;
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    // A dialog is only as tall as this.
    heightFactor: isDialog ? 1 : null,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: child,
    ),
  );
}

class _ReleaseList extends StatelessWidget {
  const _ReleaseList({
    required this.releases,
    required this.labels,
    required this.onTapLink,
    required this.isDialog,
  });

  final List<Release> releases;
  final ReleaseHighlightsLabels labels;
  final void Function(Uri uri)? onTapLink;
  final bool isDialog;

  @override
  Widget build(BuildContext context) {
    final margin = _marginOf(isDialog: isDialog);
    return ListView.separated(
      key: ReleaseHighlightsKeys.releaseList,
      // Lets the keyboard scroll it wherever the focus is.
      primary: true,
      // Keep short dialogs compact, while 7+ releases always fill the 640px
      // dialog height cap and benefit from lazy building.
      shrinkWrap: isDialog && releases.length < 7,
      padding: EdgeInsets.fromLTRB(
        margin,
        8,
        margin,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: releases.length,
      separatorBuilder: (_, _) => const Divider(height: 40),
      itemBuilder: (_, index) => _ReleaseNotes(
        release: releases[index],
        labels: labels,
        onTapLink: onTapLink,
      ),
    );
  }
}

class _ReleaseNotes extends StatelessWidget {
  const _ReleaseNotes({
    required this.release,
    required this.labels,
    required this.onTapLink,
  });

  final Release release;
  final ReleaseHighlightsLabels labels;
  final void Function(Uri uri)? onTapLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = release.date;
    // Screen readers would otherwise get each release as one long text.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              labels.releaseTitle(release.version),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (date != null)
            Text(
              MaterialLocalizations.of(context).formatShortDate(date),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          for (final section in release.sections)
            if (!section.isEmpty) ...[
              if (section.heading case final heading?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    header: true,
                    child: _Markdown(data: heading, onTapLink: onTapLink),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _Markdown(data: section.body, onTapLink: onTapLink),
              ),
            ],
        ],
      ),
    );
  }
}

class _Markdown extends StatelessWidget {
  const _Markdown({required this.data, required this.onTapLink});

  final String data;
  final void Function(Uri uri)? onTapLink;

  @override
  Widget build(BuildContext context) {
    final onTapLink = this.onTapLink;
    final style = _markdownStyle(context, hasLinks: onTapLink != null);
    return MarkdownBody(
      data: data,
      styleSheet: style,
      syntaxHighlighter: _CodeBlockHighlighter(style.code),
      fitContent: false,
      onTapLink: (_, href, _) {
        final uri = href == null ? null : Uri.tryParse(href);
        if (uri != null) onTapLink?.call(uri);
      },
      builders: {if (onTapLink == null) 'a': _PlainLinkBuilder()},
      bulletBuilder: (bullet) => _Bullet(bullet: bullet, style: style.p),
      imageBuilder: (uri, _, alt) => _NotesImage(uri: uri, alt: alt),
    );
  }
}

/// Leaves links as plain text. Without a builder, they could still be tapped.
class _PlainLinkBuilder extends MarkdownElementBuilder {}

/// Leaves out the background of inline code, since code blocks have their own.
class _CodeBlockHighlighter extends SyntaxHighlighter {
  _CodeBlockHighlighter(this.style);

  final TextStyle? style;

  @override
  TextSpan format(String source) => TextSpan(
    text: source,
    style: style?.copyWith(backgroundColor: Colors.transparent),
  );
}

/// The dot or number in front of a list item.
class _Bullet extends StatelessWidget {
  const _Bullet({required this.bullet, required this.style});

  final MarkdownBulletParameters bullet;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final isDot = bullet.style == BulletStyle.unorderedList;
    return Padding(
      padding: EdgeInsetsDirectional.only(end: isDot ? 8 : 4),
      child: ExcludeSemantics(
        excluding: isDot,
        child: Text(
          isDot ? '•' : '${bullet.index + 1}.',
          textAlign: TextAlign.end,
          style: style,
        ),
      ),
    );
  }
}

/// Sets every style, because the Markdown package fills gaps from the theme of
/// `package:flutter/material.dart`, which would be black text in dark mode.
MarkdownStyleSheet _markdownStyle(
  BuildContext context, {
  required bool hasLinks,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final base = TextStyle(color: colors.onSurface);
  final body = base.merge(theme.textTheme.bodyMedium);
  final heading = base.merge(theme.textTheme.titleSmall);
  const headingPadding = EdgeInsets.only(top: 8);
  // Translucent, to stand out on pages and dialogs alike.
  final shade = colors.onSurface.withValues(alpha: 0.08);
  return MarkdownStyleSheet(
    p: body,
    // Only what differs, so that links in bold text or headings match it.
    a: hasLinks
        ? TextStyle(
            color: colors.primary,
            decoration: TextDecoration.underline,
            decorationColor: colors.primary,
          )
        : TextStyle(color: body.color),
    code: body.copyWith(
      fontFamily: 'monospace',
      // Only Android and Linux know the name above.
      fontFamilyFallback: const ['Menlo', 'Consolas', 'Courier New'],
      backgroundColor: shade,
    ),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.bold),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    h1: heading,
    h1Padding: headingPadding,
    h2: heading,
    h2Padding: headingPadding,
    h3: heading,
    h3Padding: headingPadding,
    h4: heading,
    h4Padding: headingPadding,
    h5: heading,
    h5Padding: headingPadding,
    h6: heading,
    h6Padding: headingPadding,
    blockquote: body,
    img: body,
    checkbox: body.copyWith(color: colors.primary),
    listBullet: body,
    tableHead: body.copyWith(fontWeight: FontWeight.bold),
    tableBody: body,
    blockSpacing: 8,
    // Fits "10." at any text size.
    listIndent: MediaQuery.textScalerOf(context).scale(26),
    listBulletPadding: EdgeInsets.zero,
    tableBorder: TableBorder.all(color: colors.outlineVariant),
    tableCellsPadding: const EdgeInsets.all(8),
    tableColumnWidth: const FlexColumnWidth(),
    blockquotePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    blockquoteDecoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(color: colors.outlineVariant, width: 4),
      ),
    ),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(
      color: shade,
      borderRadius: BorderRadius.circular(8),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: colors.outlineVariant)),
    ),
  );
}

/// An image from the web or, without a scheme, from the app's assets.
class _NotesImage extends StatelessWidget {
  const _NotesImage({required this.uri, required this.alt});

  final Uri uri;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final label = alt != null && alt!.isNotEmpty ? alt : null;
    final fallback = label == null ? const SizedBox.shrink() : Text(label);
    Widget onError(BuildContext _, Object _, StackTrace? _) => fallback;
    if (uri.scheme.isEmpty && !uri.hasAuthority) {
      var path = Uri.decodeFull(uri.normalizePath().path);
      if (path.startsWith('/')) path = path.substring(1);
      if (path.isEmpty) return fallback;
      return Image.asset(path, semanticLabel: label, errorBuilder: onError);
    }
    return switch (uri.scheme) {
      'http' || 'https' => Image.network(
        uri.toString(),
        semanticLabel: label,
        errorBuilder: onError,
      ),
      _ => fallback,
    };
  }
}

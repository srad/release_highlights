// The old Material library is deprecated, but apps still use it.
// ignore_for_file: deprecated_member_use
import 'package:flutter/cupertino.dart' as old_cupertino;
import 'package:flutter/material.dart' as old;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as old_l10n;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:release_highlights/release_highlights.dart';

const _notes = '''
## 1.2.0 - 2026-01-31
Intro **bold** *italic* ~~gone~~ `code` [link](https://example.com/a).

### Heading
- item
- [x] task

> quote

```
block
```

| a | b |
|---|---|
| 1 | 2 |

![missing](assets/missing.png)

## 1.1.0
- older
''';

const _phone = Size(400, 800);
const _phoneLandscape = Size(800, 400);
const _desktop = Size(1200, 900);

final _theme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF00AA55),
    brightness: Brightness.dark,
  ),
);

Widget _newApp(Widget home, {Locale? locale}) =>
    MaterialApp(theme: _theme, home: home);

Widget _oldApp(Widget home, {Locale? locale, old.ThemeData? theme}) =>
    old.MaterialApp(
      theme: theme,
      locale: locale,
      supportedLocales: [locale ?? const Locale('en')],
      localizationsDelegates: const [
        old_l10n.GlobalMaterialLocalizations.delegate,
        old_l10n.GlobalCupertinoLocalizations.delegate,
        old_l10n.GlobalWidgetsLocalizations.delegate,
        _OldFallback<old.MaterialLocalizations>(
          old.DefaultMaterialLocalizations(),
        ),
        _OldFallback<old_cupertino.CupertinoLocalizations>(
          old_cupertino.DefaultCupertinoLocalizations(),
        ),
        _OldFallback<WidgetsLocalizations>(DefaultWidgetsLocalizations()),
      ],
      home: home,
    );

class _OldFallback<T> extends LocalizationsDelegate<T> {
  const _OldFallback(this.value);

  final T value;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) async => value;

  @override
  bool shouldReload(_OldFallback<T> old) => false;
}

void main() {
  final list = find.byKey(ReleaseHighlightsKeys.releaseList);
  final continueButton = find.byKey(ReleaseHighlightsKeys.continueButton);
  final closeButton = find.byKey(ReleaseHighlightsKeys.closeButton);
  final retryButton = find.byKey(ReleaseHighlightsKeys.retryButton);

  ReleaseHighlights create({
    ReleaseNotesLoader? loadNotes,
    bool withTheme = false,
    void Function(Uri uri)? onTapLink,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) => ReleaseHighlights(
    currentVersion: '1.2.0',
    store: MemorySeenVersionStore('1.0'),
    loadNotes: loadNotes ?? (_) async => _notes,
    theme: withTheme ? (_) => _theme : null,
    onTapLink: onTapLink,
    onError: onError,
  );

  Future<BuildContext> pumpApp(
    WidgetTester tester, {
    Widget Function(Widget home, {Locale? locale}) app = _newApp,
    Size size = _phone,
    Locale? locale,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const Placeholder(), locale: locale));
    await tester.pumpAndSettle();
    return tester.element(find.byType(Placeholder));
  }

  /// Text spans in the notes that have text of their own.
  Iterable<TextSpan> spans(WidgetTester tester) sync* {
    final texts = find.descendant(of: list, matching: find.byType(RichText));
    for (final text in tester.widgetList<RichText>(texts)) {
      final found = <TextSpan>[];
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) found.add(span);
        return true;
      });
      yield* found;
    }
  }

  for (final (name, app, withTheme) in [
    ('new', _newApp, false),
    ('old', _oldApp, true),
  ]) {
    for (final (layout, size, isDialog) in [
      ('phone', _phone, false),
      ('landscape phone', _phoneLandscape, false),
      ('desktop', _desktop, true),
    ]) {
      testWidgets('works in a $name Material app on a $layout', (tester) async {
        final context = await pumpApp(tester, app: app, size: size);
        final highlights = create(withTheme: withTheme);

        final shown = highlights.showIfUpdated(context);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), isDialog ? findsOneWidget : findsNothing);
        expect(list, findsOneWidget);
        expect(
          Theme.of(tester.element(list)).colorScheme.primary,
          _theme.colorScheme.primary,
        );
        await tester.tap(continueButton);
        await tester.pumpAndSettle();
        expect(await shown, isTrue);

        final history = highlights.showHistory(context);
        await tester.pumpAndSettle();
        expect(list, findsOneWidget);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();
        await history;
        expect(list, findsNothing);
      });
    }
  }

  // Klingon stands in for a language that Flutter has no translations for.
  for (final (language, tooltip) in [
    ('en', 'Close'),
    ('de', 'Schließen'),
    ('tlh', 'Close'),
  ]) {
    testWidgets('works in an old Material app in "$language"', (tester) async {
      final context = await pumpApp(
        tester,
        app: _oldApp,
        locale: Locale(language),
      );
      final history = create().showHistory(context);
      await tester.pumpAndSettle();
      final localizations = MaterialLocalizations.of(
        tester.element(closeButton),
      );
      expect(localizations.closeButtonTooltip, tooltip);
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      await history;
    });
  }

  testWidgets('localizes dialog barrier label in an old Material app', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final context = await pumpApp(
      tester,
      app: _oldApp,
      size: _desktop,
      locale: const Locale('de'),
    );
    final history = create().showHistory(context);
    await tester.pumpAndSettle();
    final labels = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(labels, contains('Schließen'));
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('looks like a ${brightness.name} old Material app', (
      tester,
    ) async {
      final theme = old.ThemeData(
        colorSchemeSeed: const Color(0xFFBB4400),
        brightness: brightness,
      );
      final context = await pumpApp(
        tester,
        // A toolbar can have icons of the opposite brightness.
        app: (home, {locale}) => _oldApp(
          IconTheme(
            data: IconThemeData(color: theme.colorScheme.surface),
            child: home,
          ),
          theme: theme,
        ),
      );
      final history = create().showHistory(context);
      await tester.pumpAndSettle();
      final colors = Theme.of(tester.element(list)).colorScheme;
      expect(colors.brightness, brightness);
      final difference =
          HSVColor.fromColor(colors.primary).hue -
          HSVColor.fromColor(theme.colorScheme.primary).hue;
      expect(difference.abs(), lessThan(5));
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      await history;
    });
  }

  testWidgets('follows dark mode in a monochrome old Material app', (
    tester,
  ) async {
    final theme = old.ThemeData(
      colorScheme: const old.ColorScheme.dark(primary: Colors.white),
    );
    final context = await pumpApp(
      tester,
      app: (home, {locale}) => _oldApp(home, theme: theme),
    );
    final history = create().showHistory(context);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(list)).brightness, Brightness.dark);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  for (final brightness in Brightness.values) {
    testWidgets('looks like a ${brightness.name} old Cupertino app', (
      tester,
    ) async {
      const accent = Color(0xFFBB4400);
      final context = await pumpApp(
        tester,
        app: (home, {locale}) => old_cupertino.CupertinoApp(
          theme: old_cupertino.CupertinoThemeData(
            brightness: brightness,
            primaryColor: accent,
          ),
          home: home,
        ),
      );
      final history = create().showHistory(context);
      await tester.pumpAndSettle();
      final colors = Theme.of(tester.element(list)).colorScheme;
      expect(colors.brightness, brightness);
      final difference =
          HSVColor.fromColor(colors.primary).hue -
          HSVColor.fromColor(accent).hue;
      expect(difference.abs(), lessThan(5));
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      await history;
    });
  }

  testWidgets('follows platform dark mode in an old Cupertino app', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final context = await pumpApp(
      tester,
      app: (home, {locale}) => old_cupertino.CupertinoApp(home: home),
    );
    final history = create().showHistory(context);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(list)).brightness, Brightness.dark);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('follows platform dark mode in a WidgetsApp', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final context = await pumpApp(
      tester,
      app: (home, {locale}) => WidgetsApp(
        color: Colors.blue,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: home,
      ),
    );
    final history = create().showHistory(context);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(list)).brightness, Brightness.dark);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('every text is readable in dark mode', (tester) async {
    final context = await pumpApp(tester, size: const Size(400, 3000));
    await tester.runAsync(() async {
      create(onTapLink: (_) {}).showHistory(context).ignore();
    });
    await tester.pumpAndSettle();
    final colors = _theme.colorScheme;
    final allowed = {colors.primary, colors.onSurface, colors.onSurfaceVariant};
    final texts = spans(tester).toList();
    expect(texts.length, greaterThan(15));
    for (final span in texts) {
      expect(allowed, contains(span.style?.color), reason: span.text);
    }
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
  });

  testWidgets('follows a nested theme', (tester) async {
    const textColor = Color(0xFF880000);
    final red = ThemeData(
      colorScheme: const ColorScheme.light(primary: Color(0xFFFF0000)),
      textTheme: const TextTheme(bodyMedium: TextStyle(color: textColor)),
    );
    final context = await pumpApp(
      tester,
      app: (home, {locale}) => _newApp(Theme(data: red, child: home)),
    );
    final history = create().showHistory(context);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(list)).colorScheme.primary,
      red.colorScheme.primary,
    );
    expect(spans(tester).last.style?.color, textColor);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('fits a small phone at three times the text size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final context = await pumpApp(tester, size: const Size(320, 568));
    final shown = create().showIfUpdated(context);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final notes = find.descendant(of: list, matching: find.byType(RichText));
    expect(
      tester.widget<RichText>(notes.last).textScaler.scale(10),
      closeTo(30, 0.1),
    );
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    await shown;
  });

  for (final (name, size, height) in [
    ('small phone', const Size(320, 568), 48.0),
    ('phone', _phone, 56.0),
    ('landscape phone', _phoneLandscape, 48.0),
    ('tall phone', const Size(440, 1000), 64.0),
    ('desktop', _desktop, 48.0),
  ]) {
    testWidgets('the button fits a $name', (tester) async {
      final context = await pumpApp(tester, size: size);
      final shown = create().showIfUpdated(context);
      await tester.pumpAndSettle();
      expect(tester.getSize(continueButton).height, closeTo(height, 0.1));
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      await shown;
    });
  }

  testWidgets("the button follows the app's button theme", (tester) async {
    final context = await pumpApp(
      tester,
      app: (home, {locale}) => MaterialApp(
        theme: ThemeData(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 80)),
          ),
        ),
        home: home,
      ),
    );
    final shown = create().showIfUpdated(context);
    await tester.pumpAndSettle();
    expect(tester.getSize(continueButton).height, 80);
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    await shown;
  });

  testWidgets('a short dialog is only as tall as its notes', (tester) async {
    final context = await pumpApp(tester, size: _desktop);
    final shown = create(loadNotes: (_) async => '## 1.2\n- short')
        .showIfUpdated(context);
    await tester.pumpAndSettle();
    final material = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Material),
    );
    expect(tester.getSize(material.first).height, lessThan(320));
    // Clicking outside closes it.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await shown, isTrue);
  });

  testWidgets('a long history dialog builds releases lazily', (tester) async {
    final notes = [for (var i = 40; i >= 1; i--) '## 1.0.$i\n- Release item $i']
        .join('\n\n');
    final context = await pumpApp(
      tester,
      size: _desktop,
      app: (home, {locale}) => MaterialApp(home: home),
    );
    final history = ReleaseHighlights(
      currentVersion: '1.0.40',
      store: MemorySeenVersionStore('1.0.40'),
      loadNotes: (_) async => notes,
    ).showHistory(context);
    await tester.pumpAndSettle();
    expect(find.text('Version 1.0.40'), findsOneWidget);
    expect(find.text('Version 1.0.1'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(100),
    );
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('normalizes local image paths and handles fallback images', (
    tester,
  ) async {
    final context = await pumpApp(tester);
    final history = create(
      loadNotes: (_) async => '''
## 1.2
![dot](./assets/pic.png)
![slash](/assets/other.png)
![proto](//example.com/pic.png)
![empty]()
![](assets/missing.png)
''',
    ).showHistory(context);
    await tester.pump();
    await tester.pump();
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images.map((image) => (image.image as AssetImage).assetName), [
      'assets/pic.png',
      'assets/other.png',
      'assets/missing.png',
    ]);
    expect(images.map((image) => image.semanticLabel), ['dot', 'slash', null]);
    expect(find.text('proto'), findsOneWidget);
    expect(find.text('empty'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('dot'), findsOneWidget);
    expect(find.text('slash'), findsOneWidget);
    expect(find.text(''), findsNothing);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('passes on tapped links', (tester) async {
    final context = await pumpApp(tester);
    final tapped = <Uri>[];
    final history = create(
      loadNotes: (_) async =>
          '## 1.2\n[here](https://example.com/a)\n## 1.1\n- b',
      onTapLink: tapped.add,
    ).showHistory(context);
    await tester.pumpAndSettle();
    final link = find.descendant(of: list, matching: find.byType(RichText));
    await tester.tapAt(tester.getTopLeft(link.at(1)) + const Offset(5, 5));
    expect(tapped, [Uri.parse('https://example.com/a')]);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('links look like the text around them', (tester) async {
    Future<TextSpan> pumpLink({void Function(Uri uri)? onTapLink}) async {
      final context = await pumpApp(tester);
      create(
        loadNotes: (_) async => '## 1.2\n**[here](https://example.com/a)**',
        onTapLink: onTapLink,
      ).showHistory(context).ignore();
      await tester.pumpAndSettle();
      final link = spans(tester).last;
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      return link;
    }

    final link = await pumpLink(onTapLink: (_) {});
    expect(link.recognizer, isNotNull);
    expect(link.style?.fontWeight, FontWeight.bold);
    expect(link.style?.color, _theme.colorScheme.primary);

    final plain = await pumpLink();
    expect(plain.recognizer, isNull);
    expect(plain.style?.fontWeight, FontWeight.bold);
    expect(plain.style?.color, _theme.colorScheme.onSurface);
    expect(plain.style?.decoration, isNot(TextDecoration.underline));
  });

  for (final (layout, size, barrier) in [
    ('page', _phone, null),
    (
      'dialog',
      _desktop,
      const DefaultMaterialLocalizations().modalBarrierDismissLabel,
    ),
  ]) {
    testWidgets('the keyboard scrolls a $layout', (tester) async {
      final context = await pumpApp(
        tester,
        size: size,
        // Not [_theme], which keeps the platform of the test that used it first.
        app: (home, {locale}) => MaterialApp(home: home),
      );
      final shown = create(
        loadNotes: (_) async => '## 1.2\n${'- item\n' * 100}',
      ).showIfUpdated(context);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      final scrollable = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.pixels,
        greaterThan(100),
      );
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      await shown;
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a screen reader goes through a $layout', (tester) async {
      final semantics = tester.ensureSemantics();
      final context = await pumpApp(tester, size: size);
      final shown = create(
        loadNotes: (_) async =>
            '## 1.2 - 2026-01-31\nIntro\n### New\n- one\n- two\n## 1.1\n1. old',
      ).showIfUpdated(context);
      await tester.pumpAndSettle();
      const labels = ReleaseHighlightsLabels();
      final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
      expect(
        [
          for (final node in nodes)
            if (node.label.isNotEmpty)
              '${node.flagsCollection.isHeader ? '# ' : ''}${node.label}',
        ],
        [
          '# ${labels.title}',
          '# ${labels.releaseTitle('1.2')}',
          'Jan 31, 2026',
          'Intro',
          '# New',
          'one',
          'two',
          '# ${labels.releaseTitle('1.1')}',
          '1.',
          'old',
          labels.continueButton,
          ?barrier,
        ],
      );
      final title = nodes.firstWhere((node) => node.label == labels.title);
      expect(title.flagsCollection.namesRoute, isTrue);
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      await shown;
      semantics.dispose();
    });
  }

  testWidgets('leaves room for the system bar', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    final context = await pumpApp(tester);
    final highlights = create();
    final shown = highlights.showIfUpdated(context);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(continueButton).dy, lessThan(800 - 48));
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    await shown;

    // The history scrolls below the bar, but ends above it.
    final history = highlights.showHistory(context);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(list).dy, 800);
    final padding = tester.widget<ListView>(list).padding;
    expect(padding?.resolve(TextDirection.ltr).bottom, greaterThan(48));
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('the history can be loaded again after an error', (tester) async {
    final context = await pumpApp(tester);
    final errors = <Object>[];
    var calls = 0;
    final history = create(
      loadNotes: (_) async =>
          calls++ == 0 ? throw StateError('offline') : _notes,
      onError: (error, _) => errors.add(error),
    ).showHistory(context);
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(errors.single, isStateError);
    expect(tester.getCenter(retryButton).dy, closeTo(400, 100));
    await tester.tap(retryButton);
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('the history says so when it is empty', (tester) async {
    final context = await pumpApp(tester);
    final history = create(loadNotes: (_) async => '').showHistory(context);
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(retryButton, findsNothing);
    expect(
      find.text(const ReleaseHighlightsLabels().noReleases),
      findsOneWidget,
    );
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    await history;
  });

  testWidgets('meets the accessibility guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    final context = await pumpApp(tester);
    final shown = create(onTapLink: (_) {}).showIfUpdated(context);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    await shown;
    semantics.dispose();
  });
}

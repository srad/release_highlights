import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:release_highlights/release_highlights.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _changelog = '''
## 1.3
- three
## 1.2
### Technical
- two
## 1.1
- one
''';

const _locale = Locale('en');

void main() {
  ReleaseHighlights create({
    String currentVersion = '1.2.0',
    String? seen,
    SeenVersionStore? store,
    ReleaseNotesLoader? loadNotes,
    Future<String?> Function()? previousVersion,
    bool Function(ReleaseSection section)? sectionFilter,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) => ReleaseHighlights(
    currentVersion: currentVersion,
    store: store ?? MemorySeenVersionStore(seen),
    loadNotes: loadNotes ?? (_) async => _changelog,
    previousVersion: previousVersion,
    sectionFilter: sectionFilter,
    onError: onError,
  );

  Future<List<String>> unseen(ReleaseHighlights highlights) async => [
    for (final release in await highlights.loadUnseen(locale: _locale))
      release.version,
  ];

  group('loadUnseen', () {
    test('returns every missed release', () async {
      expect(await unseen(create(seen: '1.0')), ['1.2', '1.1']);
      expect(await unseen(create(seen: '1.1')), ['1.2']);
    });

    test('returns nothing for the same or an older build', () async {
      expect(await unseen(create(seen: '1.2')), isEmpty);
      expect(await unseen(create(seen: '1.3')), isEmpty);
    });

    test('treats an empty store as a new install', () async {
      final store = MemorySeenVersionStore();
      expect(await unseen(create(store: store)), isEmpty);
      expect(store.version, '1.2.0');
    });

    test('treats a broken stored value as a new install', () async {
      final store = MemorySeenVersionStore('?');
      expect(await unseen(create(store: store)), isEmpty);
      expect(store.version, '1.2.0');
    });

    test('uses the previous version of existing users once', () async {
      final store = MemorySeenVersionStore();
      var calls = 0;
      final highlights = create(
        store: store,
        previousVersion: () async {
          calls++;
          return '1.1';
        },
      );
      expect(await unseen(highlights), ['1.2']);
      expect(store.version, '1.1');
      expect(await unseen(highlights), ['1.2']);
      expect(calls, 1);
    });

    test('treats a broken previousVersion as a new install', () async {
      final messages = <String?>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => messages.add(message);
      addTearDown(() => debugPrint = original);

      final store = MemorySeenVersionStore();
      var calls = 0;
      final highlights = create(
        store: store,
        previousVersion: () async {
          calls++;
          return '?';
        },
      );
      expect(await unseen(highlights), isEmpty);
      expect(store.version, '1.2.0');
      expect(messages.single, contains('previousVersion'));
      expect(await unseen(highlights), isEmpty);
      expect(calls, 1);
    });

    test('leaves out filtered releases', () async {
      final highlights = create(
        seen: '1.0',
        sectionFilter: (section) => section.title != 'Technical',
      );
      expect(await unseen(highlights), ['1.1']);
    });

    test('passes on the locale', () async {
      Locale? requested;
      final highlights = create(
        seen: '1.0',
        loadNotes: (locale) async {
          requested = locale;
          return _changelog;
        },
      );
      await highlights.loadUnseen(locale: const Locale('de'));
      expect(requested, const Locale('de'));
    });
  });

  test('loadHistory returns everything up to the installed version', () async {
    final releases = await create().loadHistory(locale: _locale);
    expect(releases.map((release) => release.version), ['1.2', '1.1']);
  });

  test('says so in debug mode when no heading has a version', () async {
    final messages = <String?>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => messages.add(message);
    addTearDown(() => debugPrint = original);
    await create().loadHistory(locale: _locale);
    expect(messages, isEmpty);
    await create(loadNotes: (_) async => '## New stuff\n- a')
        .loadHistory(locale: _locale);
    expect(messages.single, contains('release_highlights'));
  });

  test('markSeen never goes back to an older version', () async {
    final store = MemorySeenVersionStore('1.3');
    await create(store: store).markSeen();
    expect(store.version, '1.3');
    store.version = '1.1';
    await create(store: store).markSeen();
    expect(store.version, '1.2.0');
  });

  test('the default store uses preferences', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    const store = PreferencesSeenVersionStore();
    expect(await store.read(), isNull);
    await store.write('1.2.0');
    expect(await store.read(), '1.2.0');
  });

  group('showIfUpdated', () {
    Future<BuildContext> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      return tester.element(find.byType(SizedBox));
    }

    final list = find.byKey(ReleaseHighlightsKeys.releaseList);
    final button = find.byKey(ReleaseHighlightsKeys.continueButton);

    testWidgets('marks the version as seen only once closed', (tester) async {
      final context = await pumpApp(tester);
      final store = MemorySeenVersionStore('1.0');
      final highlights = create(store: store);
      final result = highlights.showIfUpdated(context);
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      expect(store.version, '1.0');

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await result, isTrue);
      expect(list, findsNothing);
      expect(store.version, '1.2.0');
      expect(await highlights.showIfUpdated(context), isFalse);
    });

    testWidgets('marks the version as seen after going back', (tester) async {
      final context = await pumpApp(tester);
      final store = MemorySeenVersionStore('1.0');
      final result = create(store: store).showIfUpdated(context);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await result, isTrue);
      expect(store.version, '1.2.0');
    });

    testWidgets('opens once when called twice', (tester) async {
      final context = await pumpApp(tester);
      final highlights = create(seen: '1.0');
      unawaited(highlights.showIfUpdated(context));
      unawaited(highlights.showIfUpdated(context));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(list, findsNothing);
    });

    testWidgets('showHistory opens once when called twice', (tester) async {
      final context = await pumpApp(tester);
      final highlights = create();
      final close = find.byKey(ReleaseHighlightsKeys.closeButton);
      final first = highlights.showHistory(context);
      final second = highlights.showHistory(context);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      await Future.wait([first, second]);
      expect(list, findsNothing);

      // Can be opened again once closed.
      final third = highlights.showHistory(context);
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      await third;
    });

    testWidgets('reads the store once when already up to date', (tester) async {
      final context = await pumpApp(tester);
      final store = _CountingStore('1.2.0');
      final highlights = create(store: store);
      expect(await highlights.showIfUpdated(context), isFalse);
      expect(store.reads, 1);
      expect(store.writes, 0);
    });

    testWidgets('moves on when a version has no notes', (tester) async {
      final context = await pumpApp(tester);
      final store = MemorySeenVersionStore('1.2');
      final highlights = create(currentVersion: '1.2.5', store: store);
      expect(await highlights.showIfUpdated(context), isFalse);
      expect(store.version, '1.2.5');
    });

    testWidgets('reports a failure and tries again later', (tester) async {
      final context = await pumpApp(tester);
      final store = MemorySeenVersionStore('1.0');
      final errors = <Object>[];
      final highlights = create(
        store: store,
        loadNotes: (_) async => throw StateError('offline'),
        onError: (error, _) => errors.add(error),
      );
      expect(await highlights.showIfUpdated(context), isFalse);
      expect(errors.single, isStateError);
      expect(store.version, '1.0');
    });

    testWidgets('reports to FlutterError by default', (tester) async {
      final context = await pumpApp(tester);
      final highlights = create(currentVersion: 'dev', seen: '1.0');
      expect(await highlights.showIfUpdated(context), isFalse);
      expect(tester.takeException(), isFormatException);
    });

    testWidgets('gives up if the screen is gone by then', (tester) async {
      final context = await pumpApp(tester);
      final notes = Completer<String>();
      final store = MemorySeenVersionStore('1.0');
      final result = create(
        store: store,
        loadNotes: (_) => notes.future,
      ).showIfUpdated(context);
      await tester.pumpWidget(const SizedBox.shrink());
      notes.complete(_changelog);
      expect(await result, isFalse);
      expect(store.version, '1.0');
    });

    testWidgets('loads large assets in widget tests too', (tester) async {
      final asset = utf8.encode('## 1.2\n- two\n## 1.0\n${'- one\n' * 10000}');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.allMessagesHandler = (channel, handler, message) async =>
          channel == 'flutter/assets'
          ? ByteData.sublistView(asset)
          : await handler?.call(message);
      addTearDown(() => messenger.allMessagesHandler = null);

      final context = await pumpApp(tester);
      final result = ReleaseHighlights(
        currentVersion: '1.2.0',
        store: MemorySeenVersionStore('1.1'),
      ).showIfUpdated(context);
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });

    testWidgets('the gate shows it once', (tester) async {
      final highlights = create(seen: '1.0');
      Widget app() => MaterialApp(
        home: ReleaseHighlightsGate(
          highlights: highlights,
          child: const Placeholder(),
        ),
      );
      await tester.pumpWidget(app());
      expect(find.byType(Placeholder), findsOneWidget);
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(list, findsNothing);
    });
  });
}

class _CountingStore implements SeenVersionStore {
  _CountingStore(this.version);

  String? version;
  int reads = 0;
  int writes = 0;

  @override
  Future<String?> read() async {
    reads++;
    return version;
  }

  @override
  Future<void> write(String version) async {
    writes++;
    this.version = version;
  }
}

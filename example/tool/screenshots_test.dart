// Renders the screenshots in doc/. Run from example/:
//
//   flutter test --update-goldens tool/screenshots_test.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:release_highlights/release_highlights.dart';
import 'package:release_highlights_example/main.dart';

void main() {
  setUpAll(() async {
    final fonts =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts';
    Future<ByteData> read(String name) async =>
        ByteData.sublistView(await File('$fonts/$name').readAsBytes());
    // `monospace` is a system font, so tests need something in its place.
    for (final family in ['Roboto', 'monospace']) {
      await (FontLoader(family)
            ..addFont(read('roboto-regular.ttf'))
            ..addFont(read('roboto-medium.ttf'))
            ..addFont(read('roboto-bold.ttf')))
          .load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(read('materialicons-regular.otf'))).load();
  });

  const phone = Size(360, 720);
  for (final (name, size, brightness) in [
    ('page', phone, Brightness.light),
    ('page_dark', phone, Brightness.dark),
    ('history', phone, Brightness.light),
    ('dialog', const Size(960, 680), Brightness.light),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      final (bezel, radius) = size == phone ? (8.0, 40.0) : (3.0, 16.0);
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize =
            Size(size.width + 2 * bezel, size.height + 2 * bezel) * 2;
      addTearDown(tester.view.reset);
      WidgetsApp.debugAllowBannerOverride = false;

      const picture = Key('picture');
      await tester.pumpWidget(
        DecoratedBox(
          key: picture,
          decoration: BoxDecoration(
            // Stands out on light and dark pages alike.
            color: const Color(0xFF5F6B68),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Padding(
            padding: EdgeInsets.all(bezel),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius - bezel),
              child: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: 2,
                  platformBrightness: brightness,
                  // Keeps the content clear of the round corners.
                  padding: size == phone
                      ? const EdgeInsets.symmetric(vertical: 16)
                      : EdgeInsets.zero,
                ),
                child: const ExampleApp(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (name == 'history') {
        await tester.tap(find.byKey(ReleaseHighlightsKeys.continueButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('history')));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(ReleaseHighlightsKeys.releaseList), findsOneWidget);
      await expectLater(
        find.byKey(picture),
        matchesGoldenFile('../../doc/$name.png'),
      );
      WidgetsApp.debugAllowBannerOverride = true;
      debugDisableShadows = true;
    });
  }
}

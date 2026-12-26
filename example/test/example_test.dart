import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:release_highlights/release_highlights.dart';
import 'package:release_highlights_example/main.dart';

void main() {
  testWidgets('shows the bundled changelog, then the history', (tester) async {
    final list = find.byKey(ReleaseHighlightsKeys.releaseList);
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    await tester.tap(find.byKey(ReleaseHighlightsKeys.continueButton));
    await tester.pumpAndSettle();
    expect(list, findsNothing);

    await tester.tap(find.byKey(const Key('history')));
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    await tester.tap(find.byKey(ReleaseHighlightsKeys.closeButton));
    await tester.pumpAndSettle();
    expect(list, findsNothing);
  });

  // Flutter's asset cache hangs from the second test on.
  testWidgets('loads the asset again in a second test', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    expect(find.byKey(ReleaseHighlightsKeys.releaseList), findsOneWidget);
  });
}

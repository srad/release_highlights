import 'package:material_ui/material_ui.dart';
import 'package:release_highlights/release_highlights.dart';

void main() => runApp(const ExampleApp());

/// Pretends that the user just updated from 1.3.0 to 1.4.0.
class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final _highlights = ReleaseHighlights(
    // A real app would use PackageInfo.version from package_info_plus.
    currentVersion: '1.4.0',
    // A real app would leave this out to remember the version on the device.
    store: MemorySeenVersionStore('1.3.0'),
    sectionFilter: (section) => section.title != 'Technical',
    // A real app would open the link, for example with url_launcher.
    onTapLink: (uri) => debugPrint('Tapped $uri'),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'release_highlights',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.teal,
      brightness: Brightness.dark,
    ),
    home: ReleaseHighlightsGate(
      highlights: _highlights,
      child: HomeScreen(highlights: _highlights),
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.highlights});

  final ReleaseHighlights highlights;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Home')),
    body: Center(
      child: FilledButton(
        key: const Key('history'),
        onPressed: () => highlights.showHistory(context),
        child: const Text('Version history'),
      ),
    ),
  );
}

# release_highlights

[![pub package](https://img.shields.io/pub/v/release_highlights)](https://pub.dev/packages/release_highlights)
[![pub points](https://img.shields.io/pub/points/release_highlights)](https://pub.dev/packages/release_highlights/score)
[![CI](https://github.com/srad/release_highlights/actions/workflows/ci.yaml/badge.svg?branch=main)](https://github.com/srad/release_highlights/actions/workflows/ci.yaml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](https://github.com/srad/release_highlights/blob/main/LICENSE)
![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Windows%20%7C%20macOS%20%7C%20Linux-blue)

Show users what's new after an app update, straight from your `CHANGELOG.md`.

| After an update | In dark mode | Version history |
|:---:|:---:|:---:|
| <img src="https://raw.githubusercontent.com/srad/release_highlights/main/doc/page.png" width="240" alt="The releases a user missed, on a phone"> | <img src="https://raw.githubusercontent.com/srad/release_highlights/main/doc/page_dark.png" width="240" alt="The same page in dark mode"> | <img src="https://raw.githubusercontent.com/srad/release_highlights/main/doc/history.png" width="240" alt="The history of all releases"> |

On tablets and desktops, it opens as a dialog:

![The dialog on a larger screen](https://raw.githubusercontent.com/srad/release_highlights/main/doc/dialog.png)

## Features

- **Every missed release.** Someone who goes from 1.2 to 1.5 sees 1.3, 1.4 and
  1.5.
- **Shown once.** Not to new users, and not again after it's closed.
- **Real Markdown.** Bold text, links, lists, tables, code and images.
- **Fits your app.** Uses your theme, your texts and your languages.
- **Accessible.** Works with screen readers, keyboards and large text.
- **Your UI, if you like.** Get the missed releases as data and show them your
  way.

## Getting started

Requires Flutter 3.47 or newer.

**1. Add the packages.** `package_info_plus` tells you the installed version.

```sh
flutter pub add release_highlights package_info_plus
```

**2. Add your changelog** to the assets in `pubspec.yaml`:

```yaml
flutter:
  assets:
    - CHANGELOG.md
```

**3. Wrap your home screen** in a gate:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:release_highlights/release_highlights.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final info = await PackageInfo.fromPlatform();
  final highlights = ReleaseHighlights(currentVersion: info.version);

  runApp(
    MaterialApp(
      home: ReleaseHighlightsGate(
        highlights: highlights,
        child: const HomeScreen(),
      ),
    ),
  );
}
```

That's all. A new install sees nothing. After the next update, users see what
they missed.

To see it while developing, pretend that you come from an older version:

```dart
ReleaseHighlights(
  currentVersion: info.version,
  store: MemorySeenVersionStore('1.0.0'),
);
```

### Choose the moment yourself

Without the gate, show the highlights when it suits you, for example after a
login:

```dart
await highlights.showIfUpdated(context);
```

### Add a version history

```dart
ListTile(
  title: const Text('Version history'),
  onTap: () => highlights.showHistory(context),
),
```

### If your app already has users

The first time you ship this package, nobody has a stored version yet, so
everyone looks like a new user and sees nothing. To show your existing users
the highlights right away, return the version they had before:

```dart
ReleaseHighlights(
  currentVersion: info.version,
  previousVersion: () async {
    final isExistingUser = await myDatabase.exists();
    return isExistingUser ? '1.3.0' : null;
  },
);
```

## Writing the changelog

A release starts at a heading that begins with a version:

```markdown
## Unreleased

- Not finished yet, so users never see this.

## [1.4.0] - 2026-12-01

Maps are easier on the eyes, and your recordings survive a restart.

### New

- **Dark map** that follows the system setting

### Technical

- Moved the database to a new schema
```

`## 1.4`, `## v1.4.0` and `### Release 1.4` work too. For anything else, pass a
`releaseHeading` pattern whose first group is the version.

| In the changelog | What users see |
|---|---|
| `## Unreleased` and other headings without a version | Nothing |
| Versions newer than the installed one | Nothing |
| Pre-releases such as `2.0.0-beta.1` | Only users of a pre-release see them, along with the notes for `2.0.0` |
| Build metadata, as in `1.4.0+7` | Treated as `1.4.0` |
| `<!-- comments -->` | Nothing |
| Images without `http://` or `https://` | Loaded from your app's assets |

If the file also has notes for developers, hide those sections:

```dart
sectionFilter: (section) => section.title != 'Technical',
```

## Options

| Option | What it does |
|---|---|
| `currentVersion` | The installed version. Required. |
| `assetPath` | The changelog asset. `CHANGELOG.md` by default. |
| `loadNotes` | Loads the changelog from elsewhere, or per language. |
| `releaseHeading` | Recognizes other release headings. |
| `sectionFilter` | Chooses which sections users see. |
| `previousVersion` | Tells existing users from new ones. |
| `store` | Where the last seen version is kept. The device's preferences by default. |
| `labels` | Your own texts. English by default. |
| `theme` | Your own look. The app's theme by default. |
| `onTapLink` | Opens links. They are plain text without it. |
| `onError` | Handles errors. They go to `FlutterError` by default, and never stop your app. |

### Languages

```dart
ReleaseHighlights(
  currentVersion: info.version,
  loadNotes: (locale) => rootBundle.loadString(
    locale.languageCode == 'de' ? 'CHANGELOG.de.md' : 'CHANGELOG.md',
  ),
  labels: (context) => ReleaseHighlightsLabels(
    title: AppLocalizations.of(context).whatsNew,
    continueButton: AppLocalizations.of(context).continueButton,
  ),
);
```

### Links

With `url_launcher`:

```dart
onTapLink: (uri) => launchUrl(uri),
```

### Theme

The highlights use your app's theme. To change only them, pass a `theme`.

If your app still imports `package:flutter/material.dart`, its theme can't be
read, because this package uses `material_ui`. The highlights still follow your
app's brightness and primary color. To control the rest, add `material_ui` to
your app:

```dart
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as material_ui;

ReleaseHighlights(
  currentVersion: info.version,
  theme: (context) => material_ui.ThemeData(
    colorScheme: material_ui.ColorScheme.fromSeed(
      seedColor: Colors.teal,
      brightness: Theme.of(context).brightness,
    ),
  ),
);
```

### Your own UI

```dart
final releases = await highlights.loadUnseen(locale: const Locale('en'));
for (final release in releases) {
  print('${release.version}: ${release.markdown}');
}
await highlights.markSeen();
```

## Testing your app

Pass a `MemorySeenVersionStore`, and find the buttons by their
`ReleaseHighlightsKeys`:

```dart
final highlights = ReleaseHighlights(
  currentVersion: '1.4.0',
  store: MemorySeenVersionStore('1.3.0'),
);
// …
await tester.tap(find.byKey(ReleaseHighlightsKeys.continueButton));
```

## Coming from flutter_whatsnew

| flutter_whatsnew | release_highlights |
|---|---|
| `ScheduledWhatsNewPage(details:, appVersion:, child:)` | `ReleaseHighlightsGate(highlights:, child:)` |
| `WhatsNewPage.changelog(path:)` | `ReleaseHighlights(assetPath:)` and `showHistory()` |
| `WhatsNewPage(items:)` | Write the items in your changelog |
| `title`, `buttonText` | `labels` |
| `backgroundColor`, `buttonColor` | `theme` |
| `delay` | Call `showIfUpdated()` when you're ready |

To carry over the version it stored:

```dart
previousVersion: () async {
  final preferences = await SharedPreferences.getInstance();
  return preferences.getString('last-app-version');
},
```

## Contributing

Bug reports and ideas are welcome in the
[issue tracker](https://github.com/srad/release_highlights/issues). The
[example](https://github.com/srad/release_highlights/tree/main/example) is a
good place to try changes. To render the screenshots again, run this in
`example/`:

```sh
flutter test --update-goldens tool/screenshots_test.dart
```

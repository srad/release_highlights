import 'package:flutter_test/flutter_test.dart';
import 'package:release_highlights/release_highlights.dart';

void main() {
  List<String> versions(String markdown, {RegExp? releaseHeading}) => [
    for (final release in Changelog.parse(
      markdown,
      releaseHeading: releaseHeading,
    ).releases)
      release.version,
  ];

  group('release headings', () {
    test('accepts the common formats', () {
      const headings = {
        '## 1.4': '1.4',
        '## 1.4.0': '1.4.0',
        '## v1.4.0': '1.4.0',
        '## [1.4.0] - 2026-01-31': '1.4.0',
        '## [1.4.0](https://example.com/a...b) (2026-01-31)': '1.4.0',
        '## [v1.4.0]': '1.4.0',
        '## 1.4.0+23 (draft)': '1.4.0+23',
        '## 2.0.0-beta.1': '2.0.0-beta.1',
        '### Release 1.4': '1.4',
        '# Version 1.4: Faster maps': '1.4',
        '## 1.4.0 ##': '1.4.0',
        '   ## 1.4.0': '1.4.0',
      };
      headings.forEach((heading, version) {
        expect(versions('$heading\n- a'), [version], reason: heading);
      });
    });

    test('ignores other headings', () {
      for (final heading in [
        '# Changelog',
        '## Unreleased',
        '## Unreleased - regional maps (v0.5)',
        '## Release notes',
        '## 2026',
        '##1.4.0',
        '    ## 1.4.0',
        '1.4.0',
      ]) {
        expect(versions('$heading\n- a'), isEmpty, reason: heading);
      }
    });

    test('reads dates and ignores impossible ones', () {
      DateTime? date(String heading) =>
          Changelog.parse('$heading\n- a').releases.single.date;
      expect(date('## [1.4.0] - 2026-01-31'), DateTime(2026, 1, 31));
      expect(date('## 1.4.0 (2024-02-29)'), DateTime(2024, 2, 29));
      expect(
        date('## [1.4.0](https://example.com/2026-99-99) (2026-01-31)'),
        DateTime(2026, 1, 31),
      );
      expect(date('## 1.4.0'), isNull);
      for (final invalid in [
        '2026-02-29',
        '2026-02-31',
        '2026-13-01',
        '2026-00-10',
        '2026-01-00',
      ]) {
        expect(date('## 1.4.0 - $invalid'), isNull, reason: invalid);
      }
    });

    test('accepts a custom pattern', () {
      expect(
        versions(
          '## MyApp 1.4 build 7\n- a\n## Other 1.3\n- b',
          releaseHeading: RegExp(r'^MyApp (\S+)'),
        ),
        ['1.4'],
      );
      final leadingDate = Changelog.parse(
        '## 2026-01-31 - MyApp 1.4\n- a',
        releaseHeading: RegExp(r'MyApp (\S+)'),
      ).releases.single;
      expect(leadingDate.version, '1.4');
      expect(leadingDate.date, DateTime(2026, 1, 31));
    });

    test('finds patch releases one level below', () {
      final releases = Changelog.parse('''
### [1.1.1](https://example.com) (2026-02-01)

### Bug Fixes
- patch

## 1.1.0 (2026-01-01)

### 2.0 migration
- minor
''').releases;
      expect(releases.map((release) => release.version), ['1.1.1', '1.1.0']);
      expect(releases.first.sections.single.title, 'Bug Fixes');
      expect(releases.last.sections.single.title, '2.0 migration');
    });

    test('sorts newest first and keeps repeated versions in file order', () {
      expect(versions('## 1.2.0\n- a\n## 1.10.0+2\n- b\n## 1.10.0+1\n- c'), [
        '1.10.0+2',
        '1.10.0+1',
        '1.2.0',
      ]);
    });
  });

  group('notes', () {
    Release single(String markdown) =>
        Changelog.parse(markdown).releases.single;

    test('leaves out unreleased notes', () {
      final release = single('## Unreleased\n### New\n- soon\n## 1.0\n- now');
      expect(release.markdown, '- now');
    });

    test('splits sections and drops empty ones from the Markdown', () {
      final release = single('''
## 1.0
Hello.

### Added
- one

#### Details
More.

### Fixed

### Changed
- two
''');
      expect(release.sections.map((section) => section.title), [
        null,
        'Added',
        'Fixed',
        'Changed',
      ]);
      expect(
        release.markdown,
        'Hello.\n\n### Added\n\n- one\n\n#### Details\nMore.\n\n'
        '### Changed\n\n- two',
      );
    });

    test('is empty without any text', () {
      expect(single('## 1.0\n\n### Added\n\n').isEmpty, isTrue);
      expect(single('## 1.0').isEmpty, isTrue);
      expect(single('## 1.0\n- a').isEmpty, isFalse);
    });

    test('filters sections', () {
      final release = single(
        '## 1.0\n### Technical changes\n- a\n### User-facing changes\n- b',
      ).whereSections((section) => section.title != 'Technical changes');
      expect(release.markdown, '### User-facing changes\n\n- b');
    });

    test('carries over the link definitions it uses', () {
      final releases = Changelog.parse('''
## [1.1.0]
- Fix [#12] and [the docs][Docs]
## [1.0.0]
- Start

[1.1.0]: https://example.com/1.1.0
[#12]: https://example.com/12
[docs]: https://example.com/docs
[#13]: https://example.com/13
''').releases;
      expect(
        releases.first.markdown,
        '- Fix [#12] and [the docs][Docs]\n\n'
        '[#12]: https://example.com/12\n[docs]: https://example.com/docs',
      );
      expect(releases.last.markdown, '- Start');
    });

    test('matches link labels across case, spaces and line breaks', () {
      const definition = '[release  NOTES]: <https://example.com> "Title"';
      const notes = '- See [Release\n  notes]\n\n$definition';
      expect(single('## 1.0\n$notes').markdown, notes);
      expect(single('## 1.0\n- a\n\n$definition').markdown, '- a');
    });

    test('gives sections the link definitions they use', () {
      final section = single(
        '## 1.0\n### Fixed [#1]\n- a [#2]\n\n[#1]: b\n[#2]: c',
      ).sections.single;
      expect(section.heading, '### Fixed [#1]\n\n[#1]: b');
      expect(section.body, '- a [#2]\n\n[#2]: c');
    });

    test('keeps notes that only look like link definitions', () {
      const notes = '[Android]: Fixed a crash on start\n[^1]: Footnote';
      expect(single('## 1.0\n$notes').markdown, notes);
    });

    test('finds the end of a code block in a list item', () {
      final releases = Changelog.parse('''
## 1.1
- ```sh
  # 1.0.5
  run
  ```
1. ~~~
   # 1.0.4
   ~~~
## 1.0
- a
''').releases;
      expect(releases.map((release) => release.version), ['1.1', '1.0']);
    });

    test('leaves code blocks alone', () {
      final release = single('''
## 1.0
- Run:
  ```md
  <!-- kept -->
# 0.9
[a]: b
  ```
~~~~
~~~
# 0.8
~~~~
- end
''');
      expect(release.markdown, contains('<!-- kept -->'));
      expect(release.markdown, contains('# 0.9\n[a]: b'));
      expect(release.markdown, contains('# 0.8'));
      expect(release.markdown, endsWith('- end'));
    });

    test('hides comments', () {
      final release = single('''
<!-- ## 3.0 -->
## 1.0
<!-- TODO -->
- a
<!--
## 2.0
- secret
--> - b
- c <!-- JIRA-1 --> d <!-- JIRA-2 -->
- <!-- JIRA-3 --> e
    <!-- deeper -->
- <!-- secret
  ## 1.5
  secret -->
- `<!-- shown -->` and <!-- hidden --> ``<!--``
''');
      expect(release.version, '1.0');
      expect(release.markdown.split('\n').where((line) => line.isNotEmpty), [
        '- a',
        ' - b',
        '- c  d',
        '-  e',
        '- `<!-- shown -->` and  ``<!--``',
      ]);
    });

    test('keeps paragraphs around a comment apart', () {
      expect(single('## 1.0\na\n<!-- TODO -->\nb').markdown, 'a\n\nb');
    });

    test('handles Windows line endings', () {
      expect(single('## 1.0\r\n- a\r\n- b\r\n').markdown, '- a\n- b');
    });

    test('handles an empty changelog', () {
      expect(versions(''), isEmpty);
    });
  });

  group('upTo', () {
    final changelog = Changelog.parse('''
## 3.0.0 (in development)
- d
## 2.0.0
- c
## 2.0.0-beta.1
- beta
## 1.1
- b
## 1.0
- a
''');
    List<String> upTo(String version, {String? after}) => [
      for (final release in changelog.upTo(version, after: after))
        release.version,
    ];

    test('stops at the installed version', () {
      expect(upTo('2.0.0'), ['2.0.0', '1.1', '1.0']);
      expect(upTo('0.9'), isEmpty);
    });

    test('starts after the last seen version', () {
      expect(upTo('2.0.0', after: '1.0.0'), ['2.0.0', '1.1']);
      expect(upTo('2.0.0', after: '2.0.0+4'), isEmpty);
    });

    test('includes pre-releases only for pre-releases', () {
      expect(upTo('2.0.0', after: '1.1'), ['2.0.0']);
      expect(upTo('2.0.0-beta.1', after: '1.1'), ['2.0.0', '2.0.0-beta.1']);
      expect(upTo('2.0.0-alpha', after: '1.1'), ['2.0.0']);
    });

    test('shows a release again after its pre-releases', () {
      expect(upTo('2.0.0-beta.1', after: '2.0.0-alpha'), ['2.0.0-beta.1']);
      expect(upTo('2.0.0', after: '2.0.0-beta.1'), ['2.0.0']);
    });

    test('shows each release once to builds with a suffix', () {
      expect(upTo('1.0-debug'), ['1.0']);
      expect(upTo('1.1-debug', after: '1.0-debug'), ['1.1']);
    });

    test('rejects an invalid version', () {
      expect(() => upTo('next'), throwsFormatException);
    });
  });
}

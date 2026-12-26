import 'dart:convert';

import 'app_version.dart';

/// A part of a release's notes, such as "Added" or "Fixed".
///
/// [heading] and [body] can each be rendered on their own. They include the
/// link definitions they use (`[#12]: https://…`), which changelogs often
/// collect at the end of the file.
class ReleaseSection {
  /// Creates a section from its [title], [heading] and [body].
  const ReleaseSection({this.title, this.heading, required this.body});

  /// The heading's text, or null for notes that come before any heading.
  final String? title;

  /// The heading as Markdown, including its `#` characters.
  final String? heading;

  /// The notes below the heading, as Markdown.
  final String body;

  /// Whether there is nothing below the heading.
  bool get isEmpty => body.trim().isEmpty;
}

/// The notes for one version.
class Release {
  /// Creates a release.
  const Release({required this.version, this.date, required this.sections});

  /// The version as written in the changelog, such as `1.4` or `2.0.0-beta.1`.
  final String version;

  /// The release date, if the heading has one written as `YYYY-MM-DD`.
  final DateTime? date;

  /// The notes, split at their topmost headings.
  final List<ReleaseSection> sections;

  /// Whether there are no notes to show.
  bool get isEmpty => sections.every((section) => section.isEmpty);

  /// All notes as Markdown, without empty sections.
  String get markdown => [
    for (final section in sections)
      if (!section.isEmpty) [?section.heading, section.body].join('\n\n'),
  ].join('\n\n');

  /// A copy that keeps only the sections that pass [test].
  Release whereSections(bool Function(ReleaseSection section) test) => Release(
    version: version,
    date: date,
    sections: sections.where(test).toList(),
  );
}

/// A parsed changelog.
class Changelog {
  const Changelog._(this.releases);

  /// Parses [markdown].
  ///
  /// A release starts at a heading (`#` style) that begins with a version:
  /// `1.4`, `v1.2.0`, `[1.2.0] - 2026-01-31`, `Release 1.4` or `Version 1.4`.
  /// Other headings at that level, such as "Unreleased", are left out along
  /// with their notes. HTML comments are left out too.
  ///
  /// Pass [releaseHeading] if your headings look different. It is matched
  /// against the heading's text, and its first group must be the version.
  factory Changelog.parse(String markdown, {RegExp? releaseHeading}) {
    final document = _Document.read(markdown);
    final matcher = _HeadingMatcher(releaseHeading);

    int? releaseLevel;
    for (final line in document.lines) {
      final level = line.level;
      if (level == null || matcher.match(line.title!) == null) continue;
      if (releaseLevel == null || level < releaseLevel) releaseLevel = level;
    }
    if (releaseLevel == null) return const Changelog._([]);

    final found = <({AppVersion version, _HeadingMatch heading})>[];
    final bodies = <List<_Line>>[];
    List<_Line>? body;
    for (final line in document.lines) {
      final level = line.level;
      if (level != null) {
        final match = matcher.match(line.title!, strict: level > releaseLevel);
        if (match != null) {
          found.add((version: match.parsedVersion, heading: match));
          bodies.add(body = []);
          continue;
        }
        if (level <= releaseLevel) body = null;
      }
      body?.add(line);
    }

    // Newest first. The index keeps repeated versions in file order, since
    // List.sort isn't stable.
    final order = List.generate(found.length, (index) => index)
      ..sort((a, b) {
        final result = found[b].version.compareTo(found[a].version);
        return result != 0 ? result : a.compareTo(b);
      });
    return Changelog._([
      for (final index in order)
        Release(
          version: found[index].heading.version,
          date: found[index].heading.date,
          sections: _sections(bodies[index], links: document.links),
        ),
    ]);
  }

  /// All releases, newest first.
  final List<Release> releases;

  /// The releases up to and including [version], newest first.
  ///
  /// With [after], only those newer than that version.
  ///
  /// If [version] is a pre-release such as `2.0.0-beta.1` or `2.0.0-debug`,
  /// this includes the release it leads up to and earlier pre-releases, which
  /// are left out otherwise.
  ///
  /// Throws a [FormatException] if either isn't a version.
  List<Release> upTo(String version, {String? after}) {
    final newest = AppVersion.parse(version);
    final oldest = after == null ? null : AppVersion.parse(after);
    return releases.where((release) {
      final candidate = AppVersion.parse(release.version);
      if (candidate.isPreRelease && !newest.isPreRelease) return false;
      final compare = newest.isPreRelease && !candidate.isPreRelease
          ? candidate.compareNumbersTo
          : candidate.compareTo;
      return compare(newest) <= 0 && (oldest == null || compare(oldest) > 0);
    }).toList();
  }

  static List<ReleaseSection> _sections(
    List<_Line> lines, {
    required _LinkDefinitions links,
  }) {
    int? topLevel;
    for (final line in lines) {
      final level = line.level;
      if (level == null) continue;
      if (topLevel == null || level < topLevel) topLevel = level;
    }

    final sections = <ReleaseSection>[];
    _Line? heading;
    var body = <String>[];
    void close() {
      final headingText = heading?.text.trim();
      final section = ReleaseSection(
        title: heading?.title,
        heading: headingText == null ? null : links.addTo(headingText),
        body: links.addTo(_withoutBlankEdges(body)),
      );
      if (heading != null || !section.isEmpty) sections.add(section);
    }

    for (final line in lines) {
      if (line.level != null && line.level == topLevel) {
        close();
        heading = line;
        body = [];
      } else {
        body.add(line.text);
      }
    }
    close();
    return sections;
  }

  /// Drops blank lines at both ends but keeps indentation, which can matter.
  static String _withoutBlankEdges(List<String> lines) {
    bool hasText(String line) => line.trim().isNotEmpty;
    final first = lines.indexWhere(hasText);
    if (first == -1) return '';
    return lines.sublist(first, lines.lastIndexWhere(hasText) + 1).join('\n');
  }
}

/// A line of the changelog. [level] and [title] are set on headings.
class _Line {
  const _Line(this.text, {this.level, this.title});

  final String text;
  final int? level;
  final String? title;
}

/// The changelog's lines without comments, and with link definitions apart.
class _Document {
  const _Document({required this.lines, required this.links});

  factory _Document.read(String markdown) {
    final lines = <_Line>[];
    final links = _LinkDefinitions();
    RegExp? fenceEnd;
    var inComment = false;
    for (var text in LineSplitter.split(markdown)) {
      if (fenceEnd != null) {
        lines.add(_Line(text));
        if (fenceEnd.hasMatch(text)) fenceEnd = null;
        continue;
      }
      if (inComment) {
        final end = text.indexOf('-->');
        if (end == -1) continue;
        text = text.substring(end + 3);
      }
      if (inComment || text.contains('<!--')) {
        text = text.replaceAllMapped(_codeOrComment, (match) {
          final part = match[0]!;
          return part.startsWith('`') ? part : '';
        }).trimRight();
        // Only a comment that starts a line or a list item can go on over
        // several lines.
        inComment = _commentStart.hasMatch(text);
        if (inComment || _emptyItem.hasMatch(text)) text = '';
      }

      final fence = _fenceStart.firstMatch(text)?[1];
      if (fence != null) {
        fenceEnd = RegExp('^\\s*${fence[0]}{${fence.length},}\\s*\$');
        lines.add(_Line(text));
        continue;
      }
      if (links.read(text)) continue;
      final heading = _heading.firstMatch(text);
      lines.add(_Line(text, level: heading?[1]!.length, title: heading?[2]));
    }
    return _Document(lines: lines, links: links);
  }

  static final RegExp _heading = RegExp(
    r'^ {0,3}(#{1,6})[ \t]+(.+?)(?:[ \t]+#+)?[ \t]*$',
  );

  /// The start of a line, including the markers of list items.
  static const _start = r'^\s*(?:(?:[-*+]|\d{1,9}[.)])(?:\s+|$))*';

  static final RegExp _fenceStart = RegExp(
    '$_start'
    r'(`{3,}(?=[^`]*$)|~{3,})',
  );
  static final RegExp _commentStart = RegExp('$_start<!--');
  static final RegExp _emptyItem = RegExp('$_start\$');
  static final RegExp _codeOrComment = RegExp(
    r'(`+)(?!`).+?(?<!`)\1(?!`)|<!--.*?-->',
  );

  final List<_Line> lines;
  final _LinkDefinitions links;
}

/// Links that are defined apart from the text (`[#12]: https://…`).
class _LinkDefinitions {
  final Map<String, String> _byLabel = {};

  /// The label, a target and maybe a title, but nothing after that: a note
  /// such as `[Android]: Fixed a crash` isn't a definition. Neither is `[^1]:`,
  /// which is a footnote.
  static final RegExp _definition = RegExp(
    r'^ {0,3}\[(?!\^)((?:[^\[\]\\]|\\.)+)\]:\s*(?:<[^<>]*>|\S+)'
    r'''(?:\s+(?:"[^"]*"|'[^']*'|\([^()]*\)))?\s*$''',
  );
  static final RegExp _label = RegExp(r'\[((?:[^\[\]\\]|\\.)+)\]');
  static final RegExp _whitespace = RegExp(r'\s+');

  /// Remembers [line] if it is a definition, and returns whether it is.
  bool read(String line) {
    final label = _definition.firstMatch(line)?[1];
    if (label == null) return false;
    // Markdown uses the first definition of a label.
    _byLabel.putIfAbsent(_normalize(label), line.trim);
    return true;
  }

  /// Adds the definitions that [markdown] uses to its end.
  String addTo(String markdown) {
    final used = {
      for (final match in _label.allMatches(markdown))
        ?_byLabel[_normalize(match[1]!)],
    };
    return used.isEmpty ? markdown : '$markdown\n\n${used.join('\n')}';
  }

  static String _normalize(String label) =>
      label.trim().toLowerCase().replaceAll(_whitespace, ' ');
}

class _HeadingMatch {
  const _HeadingMatch({
    required this.version,
    required this.parsedVersion,
    required this.date,
  });

  final String version;
  final AppVersion parsedVersion;
  final DateTime? date;
}

class _HeadingMatcher {
  _HeadingMatcher(this._custom);

  static final RegExp _default = RegExp(
    r'^(?:(?:release|version)\s+)?\[?v?'
    r'(\d+(?:\.\d+){1,3}(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?'
    r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?)'
    r'\]?(?=$|[\s(:,–—-])',
    caseSensitive: false,
  );
  static final RegExp _date = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');

  /// What may follow the version in a [match] with `strict`.
  static final RegExp _strictRest = RegExp(
    r'^\s*(?:$|\(|[–—:-]?\s*\d{4}-\d{2}-\d{2})',
  );

  final RegExp? _custom;

  /// Finds the version in a heading, or returns null if it has none.
  ///
  /// Some tools put patch releases one level below the others (`## 1.1.0` but
  /// `### 1.1.1`). [strict] is for those deeper levels, where a heading such
  /// as "2.0 migration" is part of the notes and not a release.
  _HeadingMatch? match(String title, {bool strict = false}) {
    final match = (_custom ?? _default).firstMatch(title);
    final version = match?[1];
    if (match == null || version == null) return null;
    final parsed = AppVersion.tryParse(version);
    if (parsed == null) return null;
    final rest = title.substring(match.end);
    if (strict && _custom == null && !_strictRest.hasMatch(rest)) return null;
    return _HeadingMatch(
      version: version,
      parsedVersion: parsed,
      date: _parseDate(rest) ?? _parseDate(title.substring(0, match.start)),
    );
  }

  static DateTime? _parseDate(String text) {
    for (final match in _date.allMatches(text)) {
      final year = int.parse(match[1]!);
      final month = int.parse(match[2]!);
      final day = int.parse(match[3]!);
      final date = DateTime(year, month, day);
      if (date.year == year && date.month == month && date.day == day) {
        return date;
      }
    }
    return null;
  }
}

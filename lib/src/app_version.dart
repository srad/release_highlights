/// A version as apps write them: one to four numbers, an optional pre-release
/// and optional build metadata.
///
/// Missing numbers count as zero, so `1.4` equals `1.4.0`. Build metadata is
/// ignored, because stores ship several builds of one version.
class AppVersion implements Comparable<AppVersion> {
  const AppVersion._({required this.numbers, required this.preRelease});

  static final RegExp _pattern = RegExp(
    r'^[vV]?(\d+(?:\.\d+){0,3})'
    r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
    r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );

  /// Parses [text], or returns null if it isn't a version.
  static AppVersion? tryParse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) return null;
    final numbers = <int>[];
    for (final part in match[1]!.split('.')) {
      final number = int.tryParse(part);
      if (number == null) return null;
      numbers.add(number);
    }
    return AppVersion._(
      numbers: numbers,
      preRelease: match[2]?.split('.') ?? const [],
    );
  }

  /// Parses [text], or throws a [FormatException] if it isn't a version.
  static AppVersion parse(String text) =>
      tryParse(text) ?? (throw FormatException('Not a version', text));

  /// The dot-separated numbers.
  final List<int> numbers;

  /// The dot-separated parts after the `-`, or an empty list.
  final List<String> preRelease;

  /// Whether this is a version such as `2.0.0-beta.1`.
  bool get isPreRelease => preRelease.isNotEmpty;

  /// Compares only the [numbers], so `2.0.0-beta.1` equals `2.0.0`.
  int compareNumbersTo(AppVersion other) {
    for (var i = 0; i < 4; i++) {
      final a = i < numbers.length ? numbers[i] : 0;
      final b = i < other.numbers.length ? other.numbers[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    return 0;
  }

  @override
  int compareTo(AppVersion other) {
    final result = compareNumbersTo(other);
    if (result != 0) return result;
    // A pre-release comes before the release it leads up to.
    if (isPreRelease != other.isPreRelease) return isPreRelease ? -1 : 1;
    for (var i = 0; i < preRelease.length; i++) {
      if (i >= other.preRelease.length) return 1;
      final result = _compareIdentifiers(preRelease[i], other.preRelease[i]);
      if (result != 0) return result;
    }
    return preRelease.length.compareTo(other.preRelease.length);
  }

  /// Orders numbers numerically and before words, as semantic versioning does.
  static int _compareIdentifiers(String a, String b) {
    final numberA = int.tryParse(a);
    final numberB = int.tryParse(b);
    if (numberA != null && numberB != null) return numberA.compareTo(numberB);
    if (numberA != null) return -1;
    if (numberB != null) return 1;
    return a.compareTo(b);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:release_highlights/src/app_version.dart';

void main() {
  int compare(String a, String b) =>
      AppVersion.parse(a).compareTo(AppVersion.parse(b));

  test('orders versions', () {
    const ascending = [
      '0.9',
      '1.0.0-alpha',
      '1.0.0-alpha.1',
      '1.0.0-alpha.beta',
      '1.0.0-beta.2',
      '1.0.0-beta.11',
      '1.0.0',
      '1.0.0.1',
      '1.2.9',
      '1.2.10',
      '1.10',
      '2',
    ];
    for (var i = 0; i < ascending.length; i++) {
      for (var j = 0; j < ascending.length; j++) {
        expect(
          compare(ascending[i], ascending[j]).sign,
          i.compareTo(j),
          reason: '${ascending[i]} and ${ascending[j]}',
        );
      }
    }
  });

  test('treats missing numbers as zero and ignores build metadata', () {
    expect(compare('1.4', '1.4.0'), 0);
    expect(compare('1.4.0+23', '1.4.0+7'), 0);
    expect(compare('v1.4', '1.4.0.0'), 0);
    expect(compare('V1.4', '1.4.0'), 0);
  });

  test('rejects anything else', () {
    for (final text in [
      '',
      'next',
      '1.',
      '1.2.3.4.5',
      '1.2 beta',
      '1.0.0-',
      '1.0.0-.',
      '1.0.0-alpha.',
      '1.0.0-alpha..1',
      '1.0.0+',
      '1.0.0+.',
      '1.0.0+1..2',
      '9' * 40,
    ]) {
      expect(AppVersion.tryParse(text), isNull, reason: text);
      expect(() => AppVersion.parse(text), throwsFormatException);
    }
  });
}

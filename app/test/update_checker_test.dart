import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/update_checker.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('latest parses a GitHub release and validates its link', () async {
    late http.Request seen;
    final checker = UpdateChecker(
      client: MockClient((request) async {
        seen = request;
        return http.Response(jsonEncode({
          'tag_name': 'v0.6.1',
          'name': 'Freehand 0.6.1',
          'html_url': 'https://github.com/cfyz1297/freehand-android/releases/tag/v0.6.1',
        }), 200);
      }),
    );
    final release = await checker.latest();
    expect(seen.url.toString(), 'https://api.github.com/repos/cfyz1297/freehand-android/releases/latest');
    expect(seen.headers['User-Agent'], 'freehand-android');
    expect(release.version, '0.6.1');
    expect(release.name, 'Freehand 0.6.1');
    expect(release.url, contains('/releases/tag/v0.6.1'));
  });

  test('latest fails closed on HTTP errors and unexpected links', () async {
    final error = UpdateChecker(client: MockClient((_) async => http.Response('rate limited', 403)));
    await expectLater(error.latest(), throwsA(isA<StateError>()));
    final bad = UpdateChecker(client: MockClient((_) async => http.Response(jsonEncode({
          'tag_name': 'v9.9.9',
          'html_url': 'https://evil.example/freehand-android/releases/tag/v9.9.9',
        }), 200)));
    await expectLater(bad.latest(), throwsA(isA<FormatException>()));
    for (final tag in ['latest', 'vNext', '']) {
      final malformed = UpdateChecker(client: MockClient((_) async => http.Response(jsonEncode({
            'tag_name': tag,
            'html_url': 'https://github.com/cfyz1297/freehand-android/releases/tag/$tag',
          }), 200)));
      await expectLater(malformed.latest(), throwsA(isA<FormatException>()));
    }
    final missing = UpdateChecker(client: MockClient((_) async => http.Response('{}', 200)));
    await expectLater(missing.latest(), throwsA(isA<FormatException>()));
  });

  test('isNewerVersion compares numeric dotted versions', () {
    expect(isNewerVersion('0.6.0', '0.6.1'), isTrue);
    expect(isNewerVersion('0.9.9', '0.10.0'), isTrue);
    expect(isNewerVersion('0.6.0+33', '0.6.0'), isFalse);
    expect(isNewerVersion('0.6.1', '0.6.0'), isFalse);
    expect(isNewerVersion('1.0', '1.0.0'), isFalse);
    expect(isNewerVersion('0.6.0', '0.6.0-rc1'), isFalse);
    expect(isNewerVersion('0.6.0-rc1', '0.6.0'), isTrue);
    expect(isNewerVersion('0.6.0-rc1', '0.6.0-rc2'), isTrue);
    expect(isNewerVersion('1.0.0-alpha', '1.0.0-alpha.1'), isTrue);
    expect(isNewerVersion('1.0.0-alpha.1', '1.0.0-alpha'), isFalse);
    expect(isNewerVersion('1.0.0-alpha.1', '1.0.0-alpha.beta'), isTrue);
    expect(isNewerVersion('1.0.0-beta', '1.0.0-1'), isFalse);
    expect(isNewerVersion('1.0.0-1', '1.0.0-beta'), isTrue);
  });
}

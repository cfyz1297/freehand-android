import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/api_client.dart';
import 'package:freehand_app/state/app_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _NoRefreshAppState extends AppState {
  @override
  Future<void> refresh() async {}
}

void main() {
  test('archiveSessions reports each removed id and still throws the first error', () async {
    final calls = <String>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        calls.add(request.url.path);
        if (request.url.path.contains('/one/')) return http.Response('{"error":"gone"}', 500);
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );
    final app = _NoRefreshAppState()..client = client;
    final removed = <String>[];
    await expectLater(
      app.archiveSessions(['one', 'two'], onRemoved: removed.add),
      throwsA(isA<ApiException>()),
    );
    expect(removed, ['two']);
    expect(calls.where((p) => p.endsWith('/flag')).length, 2);
  });

  test('deleteSessions keeps going after a failure and reports successful ids', () async {
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        if (request.url.path.contains('/one/')) return http.Response('{"error":"gone"}', 404);
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );
    final app = _NoRefreshAppState()..client = client;
    final removed = <String>[];
    await expectLater(
      app.deleteSessions(['one', 'two'], onRemoved: removed.add),
      throwsA(isA<ApiException>()),
    );
    expect(removed, ['two']);
  });

  test('pinSessions pins/unpins every selected id and reports the first error', () async {
    final requests = <http.Request>[];
    final client = FreehandClient(
      baseUrl: 'http://127.0.0.1:1',
      token: 't',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.contains('/one/')) return http.Response('{"error":"gone"}', 500);
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );
    final app = _NoRefreshAppState()..client = client;
    await expectLater(app.pinSessions(['one', 'two'], true), throwsA(isA<ApiException>()));
    expect(requests.where((r) => r.url.path.endsWith('/flag')).length, 2);
    expect(requests.every((r) => (jsonDecode(r.body) as Map)['name'] == 'pinned'), isTrue);
  });
}

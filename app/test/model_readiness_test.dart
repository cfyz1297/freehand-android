import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:freehand_android/data/models.dart';

/// Regression: /api/settings has no `ready` field; readiness lives in /api/state.
/// Using settings.ready silently disabled the composer for custom connections.
void main() {
  test('chat and composer gate on overview.ready', () {
    for (final path in ['lib/ui/chat/chat_screen.dart', 'lib/ui/shell/home_shell.dart']) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('settings?.ready')), reason: path);
      expect(source, contains('overview?.ready'), reason: path);
    }
  });

  test('session state keeps models_scope', () {
    final state = SessionState.fromJson({'id': 'x', 'cwd': '/tmp', 'models_scope': 'abc'});
    expect(state.modelsScope, 'abc');
  });
}


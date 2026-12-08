import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
}

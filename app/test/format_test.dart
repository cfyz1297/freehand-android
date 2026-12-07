import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/format.dart';

void main() {
  final now = DateTime(2026, 12, 8, 12);
  test('relative time', () {
    expect(relativeTime(now.subtract(const Duration(seconds: 5)), now: now), 'just now');
    expect(relativeTime(now.subtract(const Duration(minutes: 8)), now: now), '8m');
    expect(relativeTime(now.subtract(const Duration(hours: 3)), now: now), '3h');
    expect(relativeTime(now.subtract(const Duration(days: 2)), now: now), '2d');
  });

  test('day label', () {
    expect(dayLabel(now, now: now), 'Today');
    expect(dayLabel(now.subtract(const Duration(days: 1)), now: now), 'Yesterday');
  });

  test('tokens and files', () {
    expect(compactTokens(999), '999');
    expect(compactTokens(1234), '1.2k');
    expect(compactTokens(1200000), '1.2M');
    expect(fileSize(900), '900 B');
    expect(fileSize(2048), '2.0 KB');
  });

  test('path name', () {
    expect(pathName('/root/workspace/'), 'workspace');
    expect(pathName(null), 'No project');
  });
}

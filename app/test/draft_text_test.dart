import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/draft_text.dart';

void main() {
  test('recovered draft preserves existing text and avoids duplicates', () {
    expect(mergeRecoveredDraft('', 'lost message'), 'lost message');
    expect(mergeRecoveredDraft('new draft', 'lost message'), 'new draft\n\nlost message');
    expect(mergeRecoveredDraft('new draft', 'new draft'), 'new draft');
    expect(mergeRecoveredDraft('new draft', ''), 'new draft');
    expect(mergeRecoveredDraft('new draft', 'draft'), 'new draft');
  });
}

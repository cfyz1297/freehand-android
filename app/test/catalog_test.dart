import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/data/opencode_models.dart';

void main() {
  test('OpenCode Go base recognizes only its inference path', () {
    expect(isOpenCodeGoBase('https://opencode.ai/inference/go'), isTrue);
    expect(isOpenCodeGoBase('https://OPENCODE.AI/inference/go/'), isTrue);
    expect(isOpenCodeGoBase('https://opencode.ai/v1'), isFalse);
    expect(isOpenCodeGoBase('https://opencode.ai/inference/goodbye'), isFalse);
    expect(isOpenCodeGoBase('https://opencode.ai/inference/go-proxy'), isFalse);
    expect(isOpenCodeGoBase('http://opencode.ai/inference/go'), isFalse);
    expect(isOpenCodeGoBase('https://example.com/inference/go'), isFalse);
    expect(isOpenCodeGoBase('not a url'), isFalse);
  });

  test('fallback catalog has unique model ids and labels', () {
    final ids = openCodeGoModels.map((m) => m.id).toSet();
    expect(ids, hasLength(openCodeGoModels.length));
    expect(openCodeGoModels.every((m) => m.id.isNotEmpty && m.label.isNotEmpty), isTrue);
  });
}

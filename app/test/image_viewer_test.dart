import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/theme.dart';
import 'package:freehand_app/ui/common/image_viewer.dart';

final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='));

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  test('safeImageFileName keeps a safe basename', () {
    expect(safeImageFileName('../../etc/passwd'), 'passwd');
    expect(safeImageFileName('photo 1.PNG'), 'photo_1.PNG');
    expect(safeImageFileName('..'), 'image');
    expect(safeImageFileName('a' * 200).length, 120);
  });

  testWidgets('gallery swipes between images and exposes share and save', (tester) async {
    var shared = 0;
    var saved = 0;
    final items = [
      ImageGalleryItem(name: 'one.png', bytes: _png),
      ImageGalleryItem(name: 'two.png', bytes: _png),
    ];
    await tester.pumpWidget(wrap(ImageGalleryDialog(
      items: items,
      onShare: (_) async => shared++,
      onSave: (_) async => saved++,
    )));
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Share'));
    await tester.pump();
    expect(shared, 1);
    await tester.tap(find.byTooltip('Save'));
    await tester.pump();
    expect(saved, 1);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('double tap zooms the current image', (tester) async {
    await tester.pumpWidget(wrap(ImageGalleryDialog(
      items: [ImageGalleryItem(name: 'one.png', bytes: _png)],
    )));
    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 1);
    await tester.tap(find.byType(Image), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(Image), warnIfMissed: false);
    await tester.pump();
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.pump(const Duration(milliseconds: 400));
  });
}

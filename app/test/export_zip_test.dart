import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freehand_app/core/export_zip.dart';

void main() {
  test('exportFileName keeps a safe short name', () {
    expect(exportFileName('Fix: tests / build?'), 'Fix-tests-build');
    expect(exportFileName('  '), 'conversation');
    expect(exportFileName('a' * 100).length, 60);
  });

  test('chat ZIP contains markdown and HTML exports', () {
    final bytes = buildChatZip(title: 'My chat', markdown: '# Hello', html: '<p>Hello</p>');
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.map((file) => file.name).toSet(), {'My-chat.md', 'My-chat.html'});
    final md = utf8.decode(archive.findFile('My-chat.md')!.content as List<int>);
    final html = utf8.decode(archive.findFile('My-chat.html')!.content as List<int>);
    expect(md, '# Hello');
    expect(html, '<p>Hello</p>');
  });

  test('batch ZIP keeps duplicate titles separate', () {
    final bytes = buildChatHistoryZip(const [
      ChatExport(title: 'Same chat', markdown: '# one', html: '<p>one</p>'),
      ChatExport(title: 'Same chat', markdown: '# two', html: '<p>two</p>'),
    ]);
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.map((file) => file.name).toSet(), {
      'Same-chat.md',
      'Same-chat.html',
      'Same-chat-2.md',
      'Same-chat-2.html',
    });
    expect(utf8.decode(archive.findFile('Same-chat-2.md')!.content as List<int>), '# two');
  });
}

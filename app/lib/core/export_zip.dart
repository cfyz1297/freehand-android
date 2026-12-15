import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

String exportFileName(String title) {
  final cleaned = title
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]+'), '-')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '')
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '');
  return cleaned.isEmpty ? 'conversation' : cleaned.substring(0, cleaned.length > 60 ? 60 : cleaned.length);
}

class ChatExport {
  const ChatExport({required this.title, required this.markdown, required this.html});
  final String title;
  final String markdown;
  final String html;
}

Uint8List buildChatHistoryZip(List<ChatExport> chats) {
  final archive = Archive();
  final used = <String>{};
  for (final chat in chats) {
    final base = exportFileName(chat.title);
    var name = base;
    var counter = 2;
    while (!used.add(name)) {
      name = '$base-$counter';
      counter++;
    }
    void add(String fileName, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(fileName, bytes.length, bytes));
    }

    add('$name.md', chat.markdown);
    add('$name.html', chat.html);
  }
  return ZipEncoder().encodeBytes(archive);
}

Uint8List buildChatZip({
  required String title,
  required String markdown,
  required String html,
}) {
  final name = exportFileName(title);
  final archive = Archive();
  void add(String fileName, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(fileName, bytes.length, bytes));
  }

  add('$name.md', markdown);
  add('$name.html', html);
  return ZipEncoder().encodeBytes(archive);
}

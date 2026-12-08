import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/chat_controller.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';
import 'git_panel.dart';
import 'terminal_panel.dart';

Future<void> showWorkbenchSheet(BuildContext context, {required ChatController chat}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _Workbench(chat: chat),
  );
}

class _Workbench extends StatefulWidget {
  const _Workbench({required this.chat});
  final ChatController chat;

  @override
  State<_Workbench> createState() => _WorkbenchState();
}

class _WorkbenchState extends State<_Workbench> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return FractionallySizedBox(
      heightFactor: 0.93,
      child: Container(
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
          border: Border.all(color: p.hairline, width: 0.7),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 13, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Workbench', style: context.text.headlineSmall),
                        Text(pathName(widget.chat.state?.project ?? widget.chat.cwd), style: context.text.labelSmall?.copyWith(color: p.faint)),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: p.hairline,
              indicatorColor: p.accent,
              indicatorSize: TabBarIndicatorSize.label,
              labelColor: p.ink,
              unselectedLabelColor: p.faint,
              labelStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 12.5, fontWeight: FontWeight.w700),
              tabs: const [Tab(text: 'Files'), Tab(text: 'Changes'), Tab(text: 'Git'), Tab(text: 'Terminal')],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _FilesTab(chat: widget.chat),
                  _ChangesTab(chat: widget.chat),
                  GitPanel(chat: widget.chat),
                  TerminalPanel(chat: widget.chat),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilesTab extends StatefulWidget {
  const _FilesTab({required this.chat});
  final ChatController chat;

  @override
  State<_FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<_FilesTab> {
  FileList? _list;
  String? _path;
  bool _loading = false;
  String? _error;
  final List<String> _stack = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([String? path]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.chat.api.workbenchFiles(widget.chat.id, path: path ?? _path);
      if (!mounted) return;
      setState(() {
        _list = list;
        _path = list.folder;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _enter(FileEntry entry) {
    if (entry.isDirectory) {
      _stack.add(_path ?? '');
      _path = entry.path;
      _load(entry.path);
    } else {
      _preview(entry);
    }
  }

  void _back() {
    if (_stack.isEmpty) return;
    final previous = _stack.removeLast();
    _path = previous;
    _load(previous.isEmpty ? null : previous);
  }

  Future<void> _preview(FileEntry entry) async {
    try {
      final info = await widget.chat.api.filePreview(widget.chat.id, entry.path);
      if (!mounted) return;
      final kind = strOf(info['kind']);
      if (kind == 'image') {
        final bytes = await widget.chat.api.fileBytes(widget.chat.id, entry.path);
        if (mounted) await _showImage(context, entry.name, bytes);
      } else if (kind == 'text' || kind == 'csv' || kind == 'html') {
        final text = strOf(info['text']).isNotEmpty
            ? strOf(info['text'])
            : asList(info['rows']).map((r) => asList(r).join('\t')).join('\n');
        if (mounted) await _showText(context, entry.name, text, previewUrl: strOf(info['preview_url']));
      } else if (kind == 'pdf' && mounted) {
        final bytes = await widget.chat.api.downloadBytes(widget.chat.id, entry.path);
        if (mounted) await _showBinary(context, entry.name, bytes);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$kind preview is not available yet')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (_loading && _list == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (_error != null) return EmptyView(icon: Icons.folder_off_outlined, title: 'Could not open files', message: _error);
    final items = _list?.items ?? const <FileEntry>[];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: Row(
            children: [
              if (_stack.isNotEmpty)
                IconButton(onPressed: _back, icon: const Icon(Icons.arrow_upward_rounded, size: 18), tooltip: 'Up'),
              Expanded(
                child: Text(_path ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: p.faint)),
              ),
              IconButton(onPressed: _loading ? null : () => _load(_path), icon: const Icon(Icons.refresh_rounded, size: 18)),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyView(icon: Icons.folder_open_rounded, title: 'This folder is empty', message: 'The agent creates files here as it works.')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1, indent: 42),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Pressable(
                      onTap: () => _enter(item),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
                        child: Row(
                          children: [
                            Icon(item.isDirectory ? Icons.folder_rounded : _fileIcon(item.name), size: 18,
                                color: item.isDirectory ? p.accent : p.muted),
                            const SizedBox(width: 10),
                            Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.ink))),
                            Text(item.isDirectory ? '—' : fileSize(item.bytes), style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  IconData _fileIcon(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return switch (ext) {
      'md' => Icons.article_outlined,
      'png' || 'jpg' || 'jpeg' || 'webp' || 'gif' => Icons.image_outlined,
      'json' || 'yaml' || 'yml' => Icons.data_object_rounded,
      'dart' || 'py' || 'js' || 'ts' || 'kt' || 'java' || 'c' || 'cpp' => Icons.code_rounded,
      'txt' || 'log' => Icons.notes_rounded,
      _ => Icons.insert_drive_file_outlined,
    };
  }
}

Future<void> _showText(BuildContext context, String name, String text, {String previewUrl = ''}) async {
  final p = context.colors;
  final bytes = Uint8List.fromList(utf8.encode(text));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.86,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(
              children: [
                Expanded(child: Text(name, style: context.text.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (previewUrl.isNotEmpty)
                  IconButton(
                    tooltip: 'Open in browser',
                    onPressed: () => launchUrl(Uri.parse(previewUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_browser_rounded, size: 20),
                  ),
                IconButton(
                  tooltip: 'Share file',
                  onPressed: () => _shareFile(name, bytes),
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ],
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(14)),
              child: SingleChildScrollView(
                child: SelectableText(text, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, height: 1.55, color: p.ink)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _showImage(BuildContext context, String name, Uint8List bytes) async {
  final p = context.colors;
  await showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(bytes, fit: BoxFit.contain))),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: const TextStyle(color: Colors.white, fontSize: 12)),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Share image',
                onPressed: () => _shareFile(name, bytes),
                icon: Icon(Icons.ios_share_rounded, color: p.bg, size: 20),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<void> _showBinary(BuildContext context, String name, Uint8List bytes) async {
  final p = context.colors;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 20),
        child: Row(
          children: [
            Icon(Icons.picture_as_pdf_rounded, color: p.accent, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                  Text('${(bytes.length / 1024).round()} KB · PDF preview is not available on the phone.', style: context.text.labelSmall?.copyWith(color: p.muted)),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => _shareFile(name, bytes),
              icon: const Icon(Icons.ios_share_rounded, size: 17),
              label: const Text('Share'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _shareFile(String name, Uint8List bytes) async {
  try {
    await Share.shareXFiles([XFile.fromData(bytes, name: name)], subject: name);
  } catch (_) {
    // The platform share sheet can be unavailable in stripped Android builds; the file is still
    // visible in the workbench, so there is nothing else to do here.
  }
}
class _ChangesTab extends StatefulWidget {
  const _ChangesTab({required this.chat});
  final ChatController chat;

  @override
  State<_ChangesTab> createState() => _ChangesTabState();
}

class _ChangesTabState extends State<_ChangesTab> {
  Changes? _changes;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final changes = await widget.chat.api.changes(widget.chat.id);
      if (mounted) setState(() => _changes = changes);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (_loading) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (_error != null) return EmptyView(icon: Icons.difference_outlined, title: 'Could not read changes', message: _error);
    final patch = _changes?.patch ?? '';
    if (patch.trim().isEmpty) {
      return const EmptyView(icon: Icons.difference_outlined, title: 'No changes yet',
          message: 'Files the agent changes during this conversation appear here.');
    }
    final lines = patch.split('\n');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          child: Row(
            children: [
              Text('${_changes?.files.length ?? 0} files', style: context.text.labelSmall?.copyWith(color: p.muted)),
              const Spacer(),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18)),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: p.codeBg, borderRadius: BorderRadius.circular(12)),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 320),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: lines.map((line) {
                      final color = line.startsWith('+') && !line.startsWith('+++')
                          ? p.success
                          : line.startsWith('-') && !line.startsWith('---')
                              ? p.danger
                              : line.startsWith('@@')
                                  ? p.violet
                                  : line.startsWith('diff') || line.startsWith('index')
                                      ? p.faint
                                      : p.ink;
                      return Container(
                        color: line.startsWith('+') && !line.startsWith('+++')
                            ? p.success.withValues(alpha: 0.07)
                            : line.startsWith('-') && !line.startsWith('---')
                                ? p.danger.withValues(alpha: 0.07)
                                : null,
                        child: Text(line.isEmpty ? ' ' : line,
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, height: 1.45, color: color)),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

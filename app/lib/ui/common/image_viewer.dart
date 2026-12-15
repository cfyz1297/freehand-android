import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n.dart';

String safeImageFileName(String name) {
  final base = name.replaceAll('\\', '/').split('/').last.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
  final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return 'image';
  return cleaned.length > 120 ? cleaned.substring(cleaned.length - 120) : cleaned;
}

class ImageGalleryItem {
  const ImageGalleryItem({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

Future<void> showImageGallery({
  required BuildContext context,
  required List<ImageGalleryItem> items,
  int initialIndex = 0,
  Future<void> Function(ImageGalleryItem item)? onShare,
  Future<void> Function(ImageGalleryItem item)? onSave,
}) {
  if (items.isEmpty) return Future.value();
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (context) => ImageGalleryDialog(
      items: items,
      initialIndex: initialIndex,
      onShare: onShare,
      onSave: onSave,
    ),
  );
}

class ImageGalleryDialog extends StatefulWidget {
  const ImageGalleryDialog({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.onShare,
    this.onSave,
  });

  final List<ImageGalleryItem> items;
  final int initialIndex;
  final Future<void> Function(ImageGalleryItem item)? onShare;
  final Future<void> Function(ImageGalleryItem item)? onSave;

  @override
  State<ImageGalleryDialog> createState() => _ImageGalleryDialogState();
}

class _ImageGalleryDialogState extends State<ImageGalleryDialog> {
  late final PageController _pages;
  late int _index;
  bool _zoomed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.items.length - 1);
    _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  ImageGalleryItem get _current => widget.items[_index];

  Future<void> _share() async {
    try {
      if (widget.onShare != null) {
        await widget.onShare!(_current);
        return;
      }
      await Share.shareXFiles([
        XFile.fromData(_current.bytes, name: safeImageFileName(_current.name), mimeType: _mime(_current.name)),
      ], subject: safeImageFileName(_current.name));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _save() async {
    try {
      if (widget.onSave != null) {
        await widget.onSave!(_current);
        return;
      }
      final saved = await FilePicker.saveFile(
        dialogTitle: tr(context, 'Save image', 'Сохранить изображение'),
        fileName: safeImageFileName(_current.name),
        bytes: _current.bytes,
        mimeType: _mime(_current.name),
      );
      if (saved == null) return;
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: tr(context, 'Close', 'Закрыть'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      '${_index + 1} / ${widget.items.length}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Share', 'Поделиться'),
                    onPressed: _share,
                    icon: const Icon(Icons.ios_share_rounded, color: Colors.white),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Save', 'Сохранить'),
                    onPressed: _save,
                    icon: const Icon(Icons.download_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(_error!, style: TextStyle(color: p.error, fontSize: 12)),
              ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                itemCount: widget.items.length,
                onPageChanged: (index) => setState(() {
                  _index = index;
                  _zoomed = false;
                  _error = null;
                }),
                itemBuilder: (context, index) => _ZoomPage(
                  key: ValueKey('$index:${widget.items[index].name}'),
                  item: widget.items[index],
                  onZoomChanged: (zoomed) {
                    if (mounted && zoomed != _zoomed) setState(() => _zoomed = zoomed);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomPage extends StatefulWidget {
  const _ZoomPage({super.key, required this.item, required this.onZoomChanged});

  final ImageGalleryItem item;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> {
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncZoom);
  }

  @override
  void dispose() {
    _transform.removeListener(_syncZoom);
    _transform.dispose();
    super.dispose();
  }

  void _syncZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed == _zoomed) return;
    _zoomed = zoomed;
    widget.onZoomChanged(zoomed);
  }

  void _toggleZoom() {
    final next = _zoomed ? Matrix4.identity() : (Matrix4.identity()..scale(2.5));
    _transform.value = next;
    _syncZoom();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: _toggleZoom,
      child: IgnorePointer(
        ignoring: !_zoomed,
        child: InteractiveViewer(
          transformationController: _transform,
          minScale: 1,
          maxScale: 5,
          panEnabled: _zoomed,
          child: Center(
            child: Image.memory(
              widget.item.bytes,
              fit: BoxFit.contain,
              semanticLabel: widget.item.name,
            ),
          ),
        ),
      ),
    );
  }
}

String _mime(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

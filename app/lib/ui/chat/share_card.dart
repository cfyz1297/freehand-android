import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n.dart';
import '../../core/share_card.dart';
import '../../core/theme.dart';
import '../common/brand.dart';
import 'markdown_view.dart';

/// Keeps one bitmap allocation bounded; the card is rejected if it is too tall.
double shareCardPixelRatio(double width, double height) {
  if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
    throw StateError('invalid card size');
  }
  if (height > 6000) throw StateError('card is too tall');
  var ratio = height > 2400 ? 1.5 : 2.0;
  const maxPixels = 12000000;
  final area = width * height;
  if (area * ratio * ratio > maxPixels) ratio = math.sqrt(maxPixels / area);
  if (ratio < 0.5) throw StateError('card is too large');
  return ratio;
}

enum ShareCardTemplate { light, dark }

/// A fixed-width image card for one answer; the preview and the PNG share this widget.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.content,
    this.template = ShareCardTemplate.light,
    this.accent,
    this.width = 360,
  });

  final ShareCardContent content;
  final ShareCardTemplate template;
  final Color? accent;
  final double width;

  @override
  Widget build(BuildContext context) {
    final base = template == ShareCardTemplate.dark ? AppPalette.dark : AppPalette.light;
    final tint = accent ?? base.accent;
    final theme = (template == ShareCardTemplate.dark ? AppTheme.dark(accent: tint) : AppTheme.light(accent: tint)).copyWith(
      extensions: [
        base.copyWith(
          accent: tint,
          accentSoft: Color.alphaBlend(tint.withOpacity(0.15), base.bg),
        ),
      ],
    );
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final p = context.colors;
          final date = content.at == null ? '' : DateFormat('d MMM yyyy').format(content.at!.toLocal());
          return Container(
            width: width,
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.hairline, width: 0.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: BrandLockup(markSize: 21, fontSize: 21)),
                    if (date.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(date, maxLines: 1, style: context.text.labelSmall?.copyWith(color: p.faint)),
                      ),
                  ],
                ),
                if (content.title.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Text(
                      content.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.headlineSmall?.copyWith(color: p.ink, height: 1.25),
                    ),
                  ),
                if (content.model.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        content.model,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(color: p.accent, fontSize: 10.5),
                      ),
                    ),
                  ),
                if (content.question.isNotEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 18),
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.hairline, width: 0.6),
                    ),
                    child: Text(
                      content.question,
                      maxLines: 10,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45),
                    ),
                  ),
                if (content.answer.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: content.plainAnswer
                        ? Text(
                            content.answer,
                            maxLines: 60,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5),
                          )
                        : FreehandMarkdown(content.answer, selectable: false, compact: true, hideImageUrl: true),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      BrushMark(size: 14),
                      const SizedBox(width: 6),
                      Text(tr(context, 'Freehand on Android', 'Freehand для Android'), style: context.text.labelSmall?.copyWith(color: p.faint)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

Future<void> showShareCardDialog(BuildContext context, {required ShareCardContent content}) {
  final accent = context.colors.accent;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => ShareCardDialog(content: content, accent: accent),
  );
}

class ShareCardDialog extends StatefulWidget {
  const ShareCardDialog({super.key, required this.content, this.accent, this.onShare});

  final ShareCardContent content;
  final Color? accent;

  /// Test seam; production shares the PNG through Android's share sheet.
  final Future<void> Function(Uint8List bytes)? onShare;

  @override
  State<ShareCardDialog> createState() => _ShareCardDialogState();
}

class _ShareCardDialogState extends State<ShareCardDialog> {
  final _cardKey = GlobalKey();
  ShareCardTemplate _template = ShareCardTemplate.light;
  bool _busy = false;
  String? _error;

  Future<Uint8List> _capture() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = _cardKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) throw StateError('card is not ready');
    final image = await boundary.toImage(pixelRatio: shareCardPixelRatio(boundary.size.width, boundary.size.height));
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PNG encoding failed');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await _capture();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (widget.onShare != null) {
        await widget.onShare!(bytes);
      } else {
        await Share.shareXFiles(
          [XFile.fromData(bytes, name: 'freehand-card.png', mimeType: 'image/png')],
          subject: widget.content.title.isEmpty ? 'Freehand' : widget.content.title,
        );
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _error = tr(context, 'Could not create the image. Try again.', 'Не удалось создать изображение. Повторите.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Container(
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(
                  children: [
                    Expanded(child: Text(tr(context, 'Share card', 'Карточка'), style: context.text.headlineSmall)),
                    IconButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(tr(context, 'Light', 'Светлая')),
                      selected: _template == ShareCardTemplate.light,
                      onSelected: _busy ? null : (_) => setState(() => _template = ShareCardTemplate.light),
                      selectedColor: p.accentSoft,
                      labelStyle: context.text.labelMedium?.copyWith(color: _template == ShareCardTemplate.light ? p.accent : p.muted),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(tr(context, 'Dark', 'Тёмная')),
                      selected: _template == ShareCardTemplate.dark,
                      onSelected: _busy ? null : (_) => setState(() => _template = ShareCardTemplate.dark),
                      selectedColor: p.accentSoft,
                      labelStyle: context.text.labelMedium?.copyWith(color: _template == ShareCardTemplate.dark ? p.accent : p.muted),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: RepaintBoundary(
                        key: _cardKey,
                        child: ShareCard(content: widget.content, template: _template, accent: widget.accent),
                      ),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(_error!, style: context.text.bodySmall?.copyWith(color: p.danger)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _share,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: Text(_busy ? tr(context, 'Creating…', 'Создаю…') : tr(context, 'Share image', 'Поделиться изображением')),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.ink,
                      foregroundColor: p.bg,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:xterm/xterm.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/chat_controller.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';

class TerminalPanel extends StatefulWidget {
  const TerminalPanel({super.key, required this.chat});
  final ChatController chat;

  @override
  State<TerminalPanel> createState() => _TerminalPanelState();
}

class _TerminalPanelState extends State<TerminalPanel> {
  final _terminal = Terminal(maxLines: 10000);
  Timer? _poll;
  String? _terminalId;
  bool _starting = true;
  bool _reading = false;
  String? _error;
  int _cursor = 0;
  List<Map<String, dynamic>> _scripts = const [];

  @override
  void initState() {
    super.initState();
    _terminal.onOutput = (data) {
      final id = _terminalId;
      if (id != null) widget.chat.api.terminalInput(widget.chat.id, id, data);
    };
    _terminal.onResize = (width, height, pixelWidth, pixelHeight) {
      final id = _terminalId;
      if (id != null) widget.chat.api.terminalResize(widget.chat.id, id, height, width);
    };
    _start();
    _loadScripts();
  }

  Future<void> _loadScripts() async {
    try {
      final data = await widget.chat.api.workbenchGet('scripts', query: {'session': widget.chat.id});
      if (mounted) setState(() => _scripts = asList(data['items']).map(asMap).toList());
    } catch (_) {
      // A project without saved scripts is normal; the terminal still works.
    }
  }

  Future<void> _start() async {
    try {
      final term = await widget.chat.api.startTerminal(widget.chat.id);
      if (!mounted) {
        unawaited(_closeQuietly(term.id));
        return;
      }
      setState(() {
        _terminalId = term.id;
        _starting = false;
      });
      _terminal.write(term.output);
      _cursor = term.cursor;
      _poll = Timer.periodic(const Duration(milliseconds: 350), (_) => _read());
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _starting = false;
        });
      }
    }
  }

  Future<void> _closeQuietly(String id) async {
    try {
      await widget.chat.api.terminalClose(widget.chat.id, id);
    } catch (_) {
      // The terminal may already be gone or the server disconnected.
    }
  }

  Future<void> _read() async {
    if (_reading) return;
    final id = _terminalId;
    if (id == null) return;
    _reading = true;
    try {
      final items = await widget.chat.api.terminals(widget.chat.id, after: _cursor);
      if (!mounted) return;
      final term = items.where((t) => t.id == id).firstOrNull;
      if (term == null) return;
      if (term.reset) {
        _terminal.write('\x1b[2J\x1b[3J\x1b[H');
        _terminal.write(term.output);
      } else if (term.output.isNotEmpty) {
        _terminal.write(term.output);
      }
      _cursor = term.cursor;
      if (term.exit != null && _poll != null) {
        _poll!.cancel();
        _poll = null;
        _terminal.write('\r\n\x1b[90m[process exited: ${term.exit}]\x1b[0m\r\n');
      }
    } catch (_) {
      // Keep the existing screen through transient polling failures.
    } finally {
      _reading = false;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    final id = _terminalId;
    if (id != null) widget.chat.api.terminalClose(widget.chat.id, id);
    super.dispose();
  }

  void _send(String data) {
    final id = _terminalId;
    if (id != null) widget.chat.api.terminalInput(widget.chat.id, id, data);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    if (_starting) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (_error != null) return EmptyView(icon: Icons.terminal_rounded, title: tr(context, 'No terminal', 'Нет терминала'), message: _error);
    return Column(
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            decoration: BoxDecoration(color: const Color(0xFF101012), borderRadius: BorderRadius.circular(12)),
            clipBehavior: Clip.antiAlias,
            child: TerminalView(_terminal, autofocus: true),
          ),
        ),
        Container(
          color: p.surface,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              if (_scripts.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: tr(context, 'Run project script', 'Запустить скрипт проекта'),
                  icon: Icon(Icons.play_circle_outline_rounded, size: 19, color: p.accent),
                  color: p.bg,
                  onSelected: (command) => _send('$command\r'),
                  itemBuilder: (context) => _scripts
                      .where((script) => strOf(script['command']).isNotEmpty)
                      .map((script) => PopupMenuItem(
                            value: strOf(script['command']),
                            child: Text(strOf(script['name'], strOf(script['command'])), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                ),
              _Key(label: 'Esc', onTap: () => _send('\x1b')),
              _Key(label: 'Tab', onTap: () => _send('\t')),
              _Key(label: 'Ctrl-C', onTap: () => _send('\x03')),
              const Spacer(),
              _Key(icon: Icons.keyboard_arrow_left_rounded, onTap: () => _send('\x1b[D')),
              _Key(icon: Icons.keyboard_arrow_up_rounded, onTap: () => _send('\x1b[A')),
              _Key(icon: Icons.keyboard_arrow_down_rounded, onTap: () => _send('\x1b[B')),
              _Key(icon: Icons.keyboard_arrow_right_rounded, onTap: () => _send('\x1b[C')),
            ],
          ),
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(7)),
        child: icon != null
            ? Icon(icon, size: 16, color: p.muted)
            : Text(label!, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.muted)),
      ),
    );
  }
}

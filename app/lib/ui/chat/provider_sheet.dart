import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/pressable.dart';
import '../common/status_dot.dart';

Future<void> showProviderSheet(BuildContext context, AppState state) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _ProviderSheet(state: state),
  );
}

class _ProviderSheet extends StatefulWidget {
  const _ProviderSheet({required this.state});
  final AppState state;

  @override
  State<_ProviderSheet> createState() => _ProviderSheetState();
}

class _ProviderSheetState extends State<_ProviderSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _refresh() async {
    await widget.state.refresh();
    if (mounted) setState(() {});
  }

  Future<void> _addKey(Credential credential) async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (context) {
        final p = context.colors;
        return AlertDialog(
          backgroundColor: p.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(credential.label, style: context.text.headlineSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Paste the API key. It is stored in Freehand\'s private folder on this phone, never in a cloud account.',
                  style: context.text.bodySmall?.copyWith(color: p.muted)),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: 'sk-…',
                  filled: true,
                  fillColor: p.surfaceAlt,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (key == null || key.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api!.login(credential.id, key: key, makeDefault: true);
      await _refresh();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addCustom() async {
    final p = context.colors;
    final name = TextEditingController(text: 'OpenCode Go');
    final base = TextEditingController(text: 'https://opencode.ai/inference/go/openai/v1');
    final model = TextEditingController(text: 'kimi-k3');
    final key = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('OpenCode / custom key', style: context.text.headlineSmall),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('For OpenCode Go or Console and any OpenAI-compatible gateway. Go uses /inference/go/openai/v1, Console uses /inference/openai/v1. The key stays on this phone.',
                    style: context.text.bodySmall?.copyWith(color: p.muted)),
                const SizedBox(height: 10),
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 8),
                TextField(
                  controller: base,
                  keyboardType: TextInputType.url,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                  decoration: const InputDecoration(labelText: 'API base', hintText: 'https://opencode.ai/inference/openai/v1'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: model,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                  decoration: const InputDecoration(labelText: 'Default model', hintText: 'kimi-k3'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: key,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(labelText: 'API key', hintText: 'sk-…'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: const Text('Save and use'),
          ),
        ],
      ),
    );
    if (ok != true) {
      name.dispose();
      base.dispose();
      model.dispose();
      key.dispose();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api!.workbenchAction('connection', {
        'operation': 'save',
        'name': name.text.trim(),
        'config': {
          'provider': 'openai-chat',
          'auth': 'api_key',
          'api_base': base.text.trim(),
          'model': model.text.trim(),
        },
        if (key.text.trim().isNotEmpty) 'key': key.text.trim(),
        'default': true,
      });
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      name.dispose();
      base.dispose();
      model.dispose();
      key.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn(Credential credential) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = asMap(await widget.state.api!.post('/api/login', {'service': credential.id}));
      final signin = asMap(result['signin']);
      final url = strOf(signin['url']);
      if (url.isEmpty) throw StateError(strOf(signin['error'], 'The sign-in could not start'));
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      for (var i = 0; i < 90; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        await widget.state.refresh();
        final row = widget.state.settings?.credentials.where((c) => c.id == credential.id).firstOrNull;
        if (row?.present == true) break;
        if (widget.state.settings?.signin['error'] != null) {
          throw StateError(strOf(widget.state.settings!.signin['error']));
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final settings = widget.state.settings;
    final credentials = settings?.credentials ?? const <Credential>[];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(width: 38, height: 4, decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99))),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text('Models & keys', style: context.text.headlineMedium)),
                if (_busy) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
              ],
            ),
            const SizedBox(height: 4),
            Text('Freehand uses the model you sign in with. Keys never leave this phone.',
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.45)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: context.text.bodySmall?.copyWith(color: p.danger)),
            ],
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: credentials.length,
                separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                itemBuilder: (context, index) {
                  final c = credentials[index];
                  final isSignIn = c.id == 'chatgpt' || c.id == 'copilot';
                  return Pressable(
                    onTap: _busy
                        ? null
                        : () async {
                            if (c.present) {
                              await widget.state.api!.useProvider(c.id);
                              await _refresh();
                            } else if (isSignIn) {
                              await _signIn(c);
                            } else {
                              await _addKey(c);
                            }
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(10)),
                            child: Icon(
                              c.id == 'chatgpt' ? Icons.chat_bubble_outline_rounded : Icons.key_rounded,
                              size: 17,
                              color: c.present ? p.success : p.muted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  c.present ? 'Connected${c.detail.isNotEmpty ? ' · ${c.detail}' : ''}' : (isSignIn ? 'Sign in in the browser' : 'Not connected'),
                                  style: context.text.labelSmall?.copyWith(color: c.present ? p.success : p.faint),
                                ),
                              ],
                            ),
                          ),
                          if (c.present)
                            StatusDot(color: p.success, size: 6)
                          else
                            Icon(Icons.add_rounded, size: 18, color: p.muted),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Pressable(
              onTap: _busy ? null : _addCustom,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.add_link_rounded, size: 18, color: p.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('OpenCode / custom key', style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                          Text('OpenAI-compatible subscription, Ollama, gateway…', style: context.text.labelSmall?.copyWith(color: p.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.add_rounded, size: 18, color: p.muted),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _refresh,
              child: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}

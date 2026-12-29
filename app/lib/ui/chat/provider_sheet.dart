import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/url_utils.dart';
import '../../core/server_url.dart';
import '../../data/models.dart';
import '../../data/opencode_models.dart';
import '../../state/app_state.dart';
import '../common/controlled_dialog.dart';
import '../common/pressable.dart';
import '../common/status_dot.dart';
import '../settings/connections_screen.dart';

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
  Map<String, dynamic>? _connections;

  @override
  void initState() {
    super.initState();
    _loadConnections();
  }

  Future<void> _loadConnections() async {
    final api = widget.state.api;
    if (api == null) return;
    try {
      final data = await api.workbenchGet('connections');
      if (mounted) setState(() => _connections = data);
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await widget.state.refresh();
    await _loadConnections();
    if (mounted) setState(() {});
  }

  Future<void> _activateConnection(String id) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api!.workbenchAction('connection', {'operation': 'activate', 'id': id});
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseConnectionModel(String id, String current) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await widget.state.api!.workbenchAction('connection-models', {'id': id});
      final models = asList(data['models']).map((e) => '$e').where((e) => e.isNotEmpty).toList();
      if (!mounted) return;
      final chosen = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.colors.bg,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => _ModelListSheet(
          models: [for (final m in models) {'id': m, 'name': m}],
          current: current,
        ),
      );
      if (chosen == null) return;
      await widget.state.api!.workbenchAction('connection', {'operation': 'activate', 'id': id, 'model': chosen});
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addKey(Credential credential) async {
    await _editKey(credential);
  }

  Future<void> _editKey(Credential credential, {bool replace = false}) async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (context) {
        final p = context.colors;
        return ControlledDialog(
          controllers: [controller],
          child: AlertDialog(
          backgroundColor: p.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
              replace
                  ? tr(context, 'Change ${credential.label}', 'Изменить ${credential.label}')
                  : credential.label,
              style: context.text.headlineSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                replace
                    ? tr(context,
                        'Paste a new API key to replace the saved one. It is stored in Freehand\'s private folder on this phone.',
                        'Вставь новый API-ключ вместо сохранённого. Он хранится в приватной папке Freehand на этом телефоне.')
                    : tr(context,
                        'Paste the API key. It is stored in Freehand\'s private folder on this phone, never in a cloud account.',
                        'Вставь API-ключ. Он хранится в приватной папке Freehand на этом телефоне, а не в облачном аккаунте.'),
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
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
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
              child: Text(tr(context, 'Save', 'Сохранить')),
            ),
          ],
          ),
        );
      },
    );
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
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => const _CustomConnectionDialog(),
    );
    if (result == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api!.workbenchAction('connection', result);
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeKey(Credential credential) async {
    final signIn = _isSignInCredential(credential);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(signIn ? tr(context, 'Sign out?', 'Выйти?') : tr(context, 'Remove API key?', 'Удалить API-ключ?')),
        content: Text(signIn
            ? tr(context, '${credential.label} will be signed out on this phone.',
                '${credential.label}: вход будет выполнен заново на этом телефоне.')
            : tr(context, '${credential.label} will be removed from this phone.',
                '${credential.label} будет удалён с этого телефона.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(signIn ? tr(context, 'Sign out', 'Выйти') : tr(context, 'Remove', 'Удалить')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api!.logout(credential.id);
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeAllKeys() async {
    final credentials = widget.state.settings?.credentials ?? const <Credential>[];
    final removable = credentials.where(_canRemove).toList();
    final items = asList(_connections?['items']).map(asMap).where((i) {
      return asMap(i['credential'])['saved'] == true;
    }).toList();
    if (removable.isEmpty && items.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(context, 'Remove all API keys?', 'Удалить все API-ключи?')),
        content: Text(tr(context,
            'All saved API keys, sign-ins and per-connection keys on this phone will be removed. Conversations and local files stay.',
            'Все сохранённые API-ключи, входы и ключи подключений на этом телефоне будут удалены. Разговоры и локальные файлы останутся.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr(context, 'Remove all', 'Удалить все'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failures = <String>[];
    for (final credential in removable) {
      try {
        await widget.state.api!.logout(credential.id);
      } catch (e) {
        failures.add('${credential.label}: $e');
      }
    }
    for (final item in items) {
      final id = strOf(item['id']);
      final name = strOf(item['name'], id);
      try {
        await widget.state.api!.workbenchAction('connection', {
          'operation': 'save',
          'id': id,
          'name': name,
          'config': asMap(item['config']),
          'remove_key': true,
        });
      } catch (e) {
        failures.add('$name: $e');
      }
    }
    try {
      await _refresh();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failures.isEmpty ? null : failures.join('\n');
        });
      }
    }
  }

  Future<void> _openConnections() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ConnectionsScreen()));
    if (mounted) await _refresh();
  }

  bool _isSignInCredential(Credential credential) => credential.id == 'chatgpt' || credential.id == 'copilot';

  bool _canRemove(Credential credential) =>
      credential.present && (_isSignInCredential(credential) || credential.source != 'sign-in');

  Future<void> _signIn(Credential credential) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final couldNotStart = tr(context, 'The sign-in could not start', 'Не удалось начать вход');
    final notHttp = tr(context, 'The sign-in link is not an http(s) address', 'Ссылка входа не является http(s) адресом');
    try {
      final result = asMap(await widget.state.api!.post('/api/login', {'service': credential.id}));
      final signin = asMap(result['signin']);
      final url = strOf(signin['url']);
      if (url.isEmpty) {
        throw StateError(strOf(signin['error'], couldNotStart));
      }
      if (!await openExternalUrl(url)) {
        throw StateError(notHttp);
      }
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

  Widget _credentialTile(Credential c) {
    final p = context.colors;
    final isSignIn = _isSignInCredential(c);
    final googleSignIn = c.source == 'sign-in' && !isSignIn;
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
                    c.present
                        ? tr(context, 'Connected${c.detail.isNotEmpty ? ' · ${c.detail}' : ''}',
                            'Подключено${c.detail.isNotEmpty ? ' · ${c.detail}' : ''}')
                        : (isSignIn ? tr(context, 'Sign in in the browser', 'Войди в браузере') : tr(context, 'Not connected', 'Не подключено')),
                    style: context.text.labelSmall?.copyWith(color: c.present ? p.success : p.faint),
                  ),
                ],
              ),
            ),
            if (c.present) StatusDot(color: p.success, size: 6),
            if (c.present && !googleSignIn)
              PopupMenuButton<String>(
                tooltip: tr(context, 'API key actions', 'Действия с API-ключом'),
                enabled: !_busy,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onSelected: (action) {
                  if (_busy) return;
                  switch (action) {
                    case 'signin':
                      _signIn(c);
                      break;
                    case 'change':
                      _editKey(c, replace: true);
                      break;
                    case 'remove':
                      _removeKey(c);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  if (isSignIn) PopupMenuItem(value: 'signin', child: Text(tr(context, 'Sign in again', 'Войти снова'))),
                  if (!isSignIn) PopupMenuItem(value: 'change', child: Text(tr(context, 'Change key', 'Сменить ключ'))),
                  if (_canRemove(c))
                    PopupMenuItem(
                        value: 'remove',
                        child: Text(isSignIn ? tr(context, 'Sign out', 'Выйти') : tr(context, 'Remove key', 'Удалить ключ'))),
                ],
              )
            else if (!c.present)
              Icon(Icons.add_rounded, size: 18, color: p.muted),
          ],
        ),
      ),
    );
  }

  Widget _connectionTile(Map<String, dynamic> item, String activeId) {
    final p = context.colors;
    final id = strOf(item['id']);
    final config = asMap(item['config']);
    final model = strOf(config['model'], 'default');
    final base = strOf(config['api_base']);
    final host = base.isEmpty ? '' : Uri.tryParse(base)?.host ?? base;
    final active = id == activeId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: _busy ? null : () => _activateConnection(id),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: active ? p.accentSoft : p.surfaceAlt, borderRadius: BorderRadius.circular(10)),
                    child: Icon(active ? Icons.check_rounded : Icons.hub_outlined, size: 18, color: active ? p.accent : p.muted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strOf(item['name'], id), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(
                          [model, if (host.isNotEmpty) host, if (active) tr(context, 'active', 'активно')].join(' · '),
                          style: context.text.labelSmall?.copyWith(color: active ? p.success : p.faint),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => _chooseConnectionModel(id, model == 'default' ? '' : model),
            child: Text(tr(context, 'Model', 'Модель'), style: context.text.labelSmall?.copyWith(color: p.accent)),
          ),
          IconButton(
            tooltip: tr(context, 'Edit connection', 'Изменить подключение'),
            onPressed: _busy ? null : _openConnections,
            icon: const Icon(Icons.edit_outlined, size: 17),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final settings = widget.state.settings;
    final credentials = settings?.credentials ?? const <Credential>[];
    final hasRemovable = credentials.any(_canRemove) ||
        asList(_connections?['items']).map(asMap).any((i) => asMap(i['credential'])['saved'] == true);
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
                Expanded(child: Text(tr(context, 'Models & keys', 'Модели и ключи'), style: context.text.headlineMedium)),
                if (_busy) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
              ],
            ),
            const SizedBox(height: 4),
            Text(tr(context, 'Freehand uses the model you sign in with. Keys never leave this phone.',
                    'Freehand использует модель, в которую ты вошёл. Ключи не покидают этот телефон.'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.45)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: context.text.bodySmall?.copyWith(color: p.danger)),
            ],
            const SizedBox(height: 14),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final c in credentials) _credentialTile(c),
                  if ((_connections?['items'] as List?)?.isNotEmpty == true) ...[
                    Divider(color: p.hairline, height: 18),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(tr(context, 'Saved connections', 'Сохранённые подключения'),
                          style: context.text.labelSmall?.copyWith(color: p.muted, fontWeight: FontWeight.w700)),
                    ),
                    for (final item in asList(_connections?['items']).map(asMap).where((i) => strOf(i['id']) != 'current'))
                      _connectionTile(item, strOf(_connections?['active'])),
                  ],
                ],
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
                          Text(tr(context, 'OpenCode / custom key', 'OpenCode / свой ключ'),
                              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                          Text(tr(context, 'OpenAI-compatible subscription, Ollama, gateway…', 'OpenAI-совместимая подписка, Ollama, шлюз…'),
                              style: context.text.labelSmall?.copyWith(color: p.muted)),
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
              child: Text(tr(context, 'Refresh', 'Обновить')),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _busy ? null : _openConnections,
                  child: Text(tr(context, 'Manage connections', 'Управление подключениями')),
                ),
                if (hasRemovable)
                  TextButton(
                    onPressed: _busy ? null : _removeAllKeys,
                    child: Text(
                      tr(context, 'Remove all API keys', 'Удалить все API-ключи'),
                      style: TextStyle(color: p.danger),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class _CustomConnectionDialog extends StatefulWidget {
  const _CustomConnectionDialog();

  @override
  State<_CustomConnectionDialog> createState() => _CustomConnectionDialogState();
}

class _CustomConnectionDialogState extends State<_CustomConnectionDialog> {
  final _name = TextEditingController(text: 'OpenCode Go');
  final _base = TextEditingController(text: 'https://opencode.ai/inference/go/openai/v1');
  final _key = TextEditingController();
  final _model = TextEditingController(text: 'kimi-k3');
  List<Map<String, dynamic>> _models = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _base.dispose();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _loadModels() async {
    final couldNotLoad = tr(context, 'Could not load models', 'Не удалось загрузить модели');
    final base = _base.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      setState(() => _error = tr(context, 'Enter the API base URL first.', 'Сначала укажи API base URL.'));
      return;
    }
    if (safeHttpBase(base) == null) {
      setState(() => _error = tr(context, 'Use https:// for a remote API; http:// is allowed only for localhost.',
          'Используй https:// для удалённого API; http:// разрешён только для localhost.'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final headers = <String, String>{'Accept': 'application/json'};
      if (_key.text.trim().isNotEmpty) headers['Authorization'] = 'Bearer ${_key.text.trim()}';
      Object? lastError;
      http.Response? response;
      for (final url in _modelsUrls(base)) {
        try {
          final got = await http.get(url, headers: headers);
          if (got.statusCode == 200) {
            response = got;
            break;
          }
          lastError = StateError('HTTP ${got.statusCode} at $url');
        } catch (e) {
          lastError = e;
        }
      }
      if (response == null) throw lastError ?? StateError(couldNotLoad);
      final data = asMap(jsonDecode(response.body));
      final raw = asList(data['data']).isNotEmpty ? asList(data['data']) : asList(data['models']);
      final items = raw.map(asMap).where((m) {
        final type = strOf(m['type'], 'chat');
        return type.isEmpty || type == 'chat';
      }).toList()
        ..sort((a, b) => strOf(a['name'], strOf(a['id'])).compareTo(strOf(b['name'], strOf(b['id']))));
      if (!mounted) return;
      setState(() {
        _models = items;
        _loading = false;
        if (items.isNotEmpty && !items.any((m) => strOf(m['id']) == _model.text.trim())) {
          _model.text = strOf(items.first['id']);
        }
      });
    } catch (e) {
      if (mounted && isOpenCodeGoBase(base)) {
        // The key may be allowed to chat but not to list models (403).
        // Keep a real selector instead of forcing the model ID to be typed.
        final fallback = openCodeGoModels
            .map((m) => <String, dynamic>{'id': m.id, 'name': m.label})
            .toList();
        setState(() {
          _loading = false;
          _models = fallback;
          _error = null;
          if (!fallback.any((m) => strOf(m['id']) == _model.text.trim())) {
            _model.text = strOf(fallback.first['id']);
          }
        });
        return;
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  /// OpenCode has used both the chat-completions path and a sibling catalog
  /// path for model discovery; try the known spellings before giving up.
  List<Uri> _modelsUrls(String base) {
    final uri = Uri.parse(base);
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    if (path.endsWith('/inference/go/openai/v1')) {
      return [
        uri.replace(path: '/inference/go/openai/v1/models'),
        uri.replace(path: '/inference/go/v1/models'),
        uri.replace(path: '/inference/go/models'),
      ];
    }
    if (path.endsWith('/inference/openai/v1')) {
      return [
        uri.replace(path: '/inference/openai/v1/models'),
        uri.replace(path: '/inference/v1/models'),
      ];
    }
    return [Uri.parse('$base/models')];
  }

  Future<void> _pickModel() async {
    if (_models.isEmpty) {
      await _loadModels();
      if (!mounted || _models.isEmpty) return;
    }
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => _ModelListSheet(models: _models, current: _model.text),
    );
    if (chosen != null) setState(() => _model.text = chosen);
  }

  void _save() {
    if (_name.text.trim().isEmpty || _base.text.trim().isEmpty || _model.text.trim().isEmpty) {
      setState(() => _error = tr(context, 'Name, API base and model are required.', 'Нужны имя, API base и модель.'));
      return;
    }
    if (safeHttpBase(_base.text.trim()) == null) {
      setState(() => _error = tr(context, 'Use https:// for a remote API; http:// is allowed only for localhost.',
          'Используй https:// для удалённого API; http:// разрешён только для localhost.'));
      return;
    }
    Navigator.pop(context, <String, Object?>{
      'operation': 'save',
      'name': _name.text.trim(),
      'config': {
        'provider': 'openai-chat',
        'auth': 'api_key',
        'api_base': _base.text.trim(),
        'model': _model.text.trim(),
      },
      if (_key.text.trim().isNotEmpty) 'key': _key.text.trim(),
      'default': true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final selected = _models.where((m) => strOf(m['id']) == _model.text.trim()).firstOrNull;
    return AlertDialog(
      backgroundColor: p.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(tr(context, 'OpenCode / custom key', 'OpenCode / свой ключ'), style: context.text.headlineSmall),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 540,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr(context, 'OpenCode Go uses /inference/go/openai/v1, Console uses /inference/openai/v1. Any OpenAI-compatible gateway works too.',
                  'OpenCode Go использует /inference/go/openai/v1, Console — /inference/openai/v1. Подойдёт и любой OpenAI-совместимый шлюз.'),
                  style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
              const SizedBox(height: 12),
              TextField(controller: _name, decoration: InputDecoration(labelText: tr(context, 'Name', 'Название'))),
              const SizedBox(height: 8),
              TextField(
                controller: _base,
                keyboardType: TextInputType.url,
                style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                decoration: InputDecoration(
                  labelText: tr(context, 'API base', 'Базовый URL API'),
                  hintText: 'https://opencode.ai/inference/go/openai/v1',
                  helperText: tr(context, 'Go: /inference/go/openai/v1 · Console: /inference/openai/v1', 'Go: /inference/go/openai/v1 · Console: /inference/openai/v1'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _key,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(labelText: tr(context, 'API key', 'API-ключ'), hintText: 'sk-…'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _model,
                      readOnly: true,
                      onTap: _loading ? null : _pickModel,
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                      decoration: InputDecoration(
                        labelText: tr(context, 'Model', 'Модель'),
                        suffixIcon: const Icon(Icons.expand_more_rounded, size: 18),
                        helperText: selected == null
                            ? tr(context, 'Tap to choose a model', 'Нажми, чтобы выбрать модель')
                            : strOf(selected['name']),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _loading ? null : _pickModel,
                    child: _loading
                        ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent))
                        : Text(tr(context, 'Choose', 'Выбрать')),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: context.text.labelSmall?.copyWith(color: p.danger)),
              ],
              if (_models.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(tr(context, '${_models.length} models loaded', 'Загружено моделей: ${_models.length}'),
                    style: context.text.labelSmall?.copyWith(color: p.faint)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel', 'Отмена'))),
        TextButton(onPressed: _loading ? null : _loadModels, child: Text(tr(context, 'Load models', 'Загрузить модели'))),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
          child: Text(tr(context, 'Save and use', 'Сохранить и использовать')),
        ),
      ],
    );
  }
}

class _ModelListSheet extends StatefulWidget {
  const _ModelListSheet({required this.models, required this.current});
  final List<Map<String, dynamic>> models;
  final String current;

  @override
  State<_ModelListSheet> createState() => _ModelListSheetState();
}

class _ModelListSheetState extends State<_ModelListSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final query = _search.text.trim().toLowerCase();
    final filtered = widget.models.where((m) {
      if (query.isEmpty) return true;
      return strOf(m['id']).toLowerCase().contains(query) || strOf(m['name']).toLowerCase().contains(query);
    }).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 6),
            child: Row(
              children: [
                Expanded(child: Text(tr(context, 'Choose a model', 'Выбери модель'), style: context.text.headlineSmall)),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: tr(context, 'Search models', 'Поиск моделей'),
                filled: true,
                fillColor: p.surfaceAlt,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final model = filtered[index];
                final id = strOf(model['id']);
                final name = strOf(model['name'], id);
                final limit = intOf(asMap(model['limit'])['context']);
                final selected = id == widget.current;
                return ListTile(
                  selected: selected,
                  selectedTileColor: p.accentSoft,
                  leading: Icon(selected ? Icons.check_circle_rounded : Icons.smart_toy_outlined,
                      size: 19, color: selected ? p.accent : p.muted),
                  title: Text(name, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    [id, if (limit > 0) tr(context, '${compactTokens(limit)} context', 'контекст ${compactTokens(limit)}')].join(' · '),
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint),
                  ),
                  onTap: () => Navigator.pop(context, id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

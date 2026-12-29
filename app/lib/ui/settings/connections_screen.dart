import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/opencode_models.dart';
import '../../core/i18n.dart';
import '../../core/server_url.dart';
import '../../state/app_state.dart';
import '../common/controlled_dialog.dart';
import '../common/empty_view.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  Map<String, dynamic> _data = const {};
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> get _items => asList(_data['items']).map(asMap).toList();
  List<Map<String, dynamic>> get _presets => asList(_data['presets']).map(asMap).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AppState>().api;
      if (api == null) throw StateError('Not connected');
      final data = await api.workbenchGet('connections');
      if (mounted) setState(() => _data = data);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mutate(Map<String, Object?> body) async {
    try {
      await context.read<AppState>().api?.workbenchAction('connection', body);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _add() async {
    final p = context.colors;
    final preset = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 6),
              child: Row(
                children: [
                  Expanded(child: Text(tr(context, 'Add a connection', 'Добавить подключение'), style: context.text.headlineSmall)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final preset in _presets)
                    ListTile(
                      title: Text(strOf(preset['name']), style: context.text.bodyMedium),
                      subtitle: Text(_presetSubtitle(preset), style: context.text.labelSmall?.copyWith(color: p.muted)),
                      onTap: () => Navigator.pop(context, preset),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (preset == null || !mounted) return;
    await _edit(preset: preset);
  }

  String _presetSubtitle(Map<String, dynamic> preset) {
    final config = asMap(preset['config']);
    final base = strOf(config['api_base']);
    return base.isNotEmpty ? base : strOf(config['provider']);
  }

  Future<void> _test(Map<String, dynamic> item) async {
    final api = context.read<AppState>().api;
    if (api == null) return;
    final id = strOf(item['id']);
    try {
      final reply = await api.models(connection: id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context, 'Connected: ${reply.models.length} models', 'Подключение работает: моделей ${reply.models.length}')),
      ));
    } catch (e) {
      if (!mounted) return;
      final base = strOf(asMap(item['config'])['api_base']);
      final text = isOpenCodeGoBase(base)
          ? tr(context,
              'OpenCode Go returned 403. Use a key from a workspace with an active Go subscription (or enable the model in Privacy). Built-in models are still selectable.',
              'OpenCode Go вернул 403. Нужен ключ из workspace с активной подпиской Go (или разреши модель в Privacy). Встроенный список моделей всё равно доступен.')
          : '$e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<String?> _chooseModel(String id, String current) async {
    final api = context.read<AppState>().api;
    if (api == null) return null;
    final item = _items.where((i) => strOf(i['id']) == id).firstOrNull;
    final base = strOf(asMap(item?['config'])['api_base']);
    try {
      List<ModelInfo> models;
      try {
        final data = await api.workbenchAction('connection-models', {'id': id});
        final names = asList(data['models']).map((e) => '$e').where((e) => e.isNotEmpty).toList();
        models = [for (final name in names) ModelInfo(id: name, label: name)];
        if (models.isEmpty && isOpenCodeGoBase(base)) models = openCodeGoModels;
      } catch (e) {
        if (!isOpenCodeGoBase(base)) rethrow;
        models = openCodeGoModels;
      }
      if (!mounted) return null;
      if (models.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context, 'No models returned for this connection. Check the key and API base.',
              'Провайдер не вернул модели. Проверь ключ и API base.')),
        ));
        return null;
      }
      final p = context.colors;
      return await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: p.bg,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
                child: Row(
                  children: [
                    Expanded(child: Text(tr(context, 'Choose a model', 'Выбери модель'), style: context.text.headlineSmall)),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: models.length,
                  itemBuilder: (context, index) {
                    final m = models[index];
                    final active = m.id == current;
                    return ListTile(
                      title: Text(m.label, style: context.text.bodyMedium),
                      subtitle: m.id == m.label
                          ? null
                          : Text(m.id, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint)),
                      trailing: active ? Icon(Icons.check_rounded, size: 17, color: p.accent) : null,
                      onTap: () => Navigator.pop(context, m.id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return null;
    }
  }

  Future<void> _updateModels(Map<String, dynamic> item) async {
    final api = context.read<AppState>().api;
    if (api == null) return;
    final id = strOf(item['id']);
    final base = strOf(asMap(item['config'])['api_base']);
    try {
      final data = await api.workbenchAction('connection-models', {'id': id});
      var models = asList(data['models']).map((e) => '$e').where((e) => e.isNotEmpty).toList();
      if (models.isEmpty && isOpenCodeGoBase(base)) {
        models = openCodeGoModels.map((m) => m.id).toList();
      }
      if (models.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr(context, 'No models returned. Check the key and API base.',
                'Модели не вернулись. Проверь ключ и API base.')),
          ));
        }
        return;
      }
      await api.workbenchAction('connection', {'operation': 'models', 'id': id, 'models': models});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context, 'Models updated: ${models.length}', 'Модели обновлены: ${models.length}')),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _edit({Map<String, dynamic>? item, Map<String, dynamic>? preset}) async {
    final p = context.colors;
    final config = Map<String, dynamic>.from(asMap(item?['config'] ?? preset?['config']));
    final name = TextEditingController(text: strOf(item?['name'], strOf(preset?['name'])));
    final base = TextEditingController(text: strOf(config['api_base']));
    final model = TextEditingController(text: strOf(config['model'], strOf(item?['default_model'])));
    final key = TextEditingController();
    final provider = strOf(config['provider'], 'openai-chat');
    final auth = strOf(config['auth'], 'api_key');
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ControlledDialog(
        controllers: [name, base, model, key],
        child: AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(item == null ? tr(context, 'New connection', 'Новое подключение') : tr(context, 'Edit connection', 'Изменить подключение'),
            style: context.text.headlineSmall),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$provider · $auth', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: p.faint)),
                const SizedBox(height: 10),
                TextField(controller: name, decoration: InputDecoration(labelText: tr(context, 'Name', 'Название'))),
                const SizedBox(height: 8),
                TextFormField(
                  controller: base,
                  keyboardType: TextInputType.url,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                  decoration: InputDecoration(labelText: tr(context, 'API base', 'Базовый URL API'), hintText: 'https://…/v1'),
                  validator: (v) {
                    final text = (v ?? '').trim();
                    if (text.isEmpty) return null;
                    return safeHttpBase(text) == null
                        ? tr(context, 'Use https:// for a remote API (http:// only for localhost)',
                            'Используй https:// для удалённого API (http:// только для localhost)')
                        : null;
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: model,
                  readOnly: item != null,
                  onTap: item == null
                      ? null
                      : () async {
                          final chosen = await _chooseModel(strOf(item['id']), model.text.trim());
                          if (chosen != null) model.text = chosen;
                        },
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: p.ink),
                  decoration: InputDecoration(
                    labelText: tr(context, 'Default model', 'Модель по умолчанию'),
                    suffixIcon: item == null ? null : const Icon(Icons.expand_more_rounded, size: 18),
                    helperText: item == null ? null : tr(context, 'Tap to choose from the provider list', 'Нажми, чтобы выбрать из списка провайдера'),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: key,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: auth == 'api_key'
                        ? tr(context, 'API key (optional)', 'API-ключ (необязательно)')
                        : tr(context, 'API key (not used for $auth)', 'API-ключ (не используется для $auth)'),
                    helperText: item == null
                        ? null
                        : tr(context, 'Leave blank to keep the current key', 'Оставь пустым, чтобы сохранить текущий ключ'),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(context, true);
            },
            style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
            child: Text(tr(context, 'Save and use', 'Сохранить и использовать')),
          ),
        ],
        ),
      ),
    );
    final body = <String, Object?>{
      'operation': 'save',
      if (item != null) 'id': item['id'],
      'name': name.text.trim(),
      'config': {
        ...config,
        if (base.text.trim().isNotEmpty) 'api_base': base.text.trim() else 'api_base': null,
        if (model.text.trim().isNotEmpty) 'model': model.text.trim(),
      },
      if (key.text.trim().isNotEmpty) 'key': key.text.trim(),
      'default': true,
    };
    if (ok != true) return;
    await _mutate(body);
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(context, 'Remove connection?', 'Удалить подключение?')),
        content: Text(tr(context, '${strOf(item['name'])} is removed from Freehand. The stored key is deleted too.',
            '${strOf(item['name'])} будет удалено из Freehand. Сохранённый ключ тоже удаляется.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context, 'Cancel', 'Отмена'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr(context, 'Remove', 'Удалить'))),
        ],
      ),
    );
    if (ok == true) await _mutate({'operation': 'delete', 'id': item['id'], 'confirm': true});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Connections', 'Подключения')),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [IconButton(onPressed: _add, icon: const Icon(Icons.add_rounded), tooltip: tr(context, 'Add a connection', 'Добавить подключение'))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
              ? EmptyView(icon: Icons.dns_outlined, title: tr(context, 'Could not load connections', 'Не удалось загрузить подключения'), message: _error)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final config = asMap(item['config']);
                    final active = strOf(_data['active']) == strOf(item['id']);
                    final credential = asMap(item['credential']);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(active ? Icons.check_circle_rounded : Icons.dns_outlined,
                          color: active ? p.accent : p.muted, size: 20),
                      title: Text(strOf(item['name']), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        [
                          strOf(config['model'], strOf(item['default_model'])),
                          strOf(config['api_base'], strOf(config['provider'])),
                          if (credential['ready'] != true) tr(context, 'key missing', 'нет ключа'),
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint),
                      ),
                      onTap: () => _edit(item: item),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: tr(context, 'Update models', 'Обновить модели'),
                            onPressed: () => _updateModels(item),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                          ),
                          IconButton(
                            tooltip: tr(context, 'Test connection', 'Проверить подключение'),
                            onPressed: () => _test(item),
                            icon: const Icon(Icons.network_check_rounded, size: 18),
                          ),
                          if (!active)
                            IconButton(
                              tooltip: tr(context, 'Use for new conversations', 'Использовать для новых разговоров'),
                              onPressed: () => _mutate({'operation': 'activate', 'id': item['id']}),
                              icon: const Icon(Icons.play_circle_outline_rounded, size: 19),
                            ),
                          IconButton(
                            tooltip: tr(context, 'Remove', 'Удалить'),
                            onPressed: () => _delete(item),
                            icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

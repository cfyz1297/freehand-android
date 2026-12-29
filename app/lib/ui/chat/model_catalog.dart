import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/opencode_models.dart';
import '../../state/app_state.dart';
import '../common/pressable.dart';
import '../settings/connections_screen.dart';

class ModelChoice {
  const ModelChoice({required this.connection, required this.model, required this.effort, required this.label});
  final String connection;
  final String model;
  final String effort;
  final String label;
}

class _Channel {
  const _Channel({required this.id, required this.name, required this.reply, this.error});
  final String id;
  final String name;
  final ModelsReply reply;
  final String? error;
}

/// A grouped model picker modelled after dsh-go: channels (connections) filter
/// the cards, the active connection opens first, and a tap applies immediately.
Future<ModelChoice?> showModelCatalog(
  BuildContext context, {
  required AppState app,
  required String connection,
  required String model,
  required String effort,
}) {
  return showModalBottomSheet<ModelChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _ModelCatalogSheet(app: app, connection: connection, model: model, effort: effort),
  );
}

class _ModelCatalogSheet extends StatefulWidget {
  const _ModelCatalogSheet({required this.app, required this.connection, required this.model, required this.effort});
  final AppState app;
  final String connection;
  final String model;
  final String effort;

  @override
  State<_ModelCatalogSheet> createState() => _ModelCatalogSheetState();
}

class _ModelCatalogSheetState extends State<_ModelCatalogSheet> {
  final _search = TextEditingController();
  List<_Channel> _channels = const [];
  String? _shown;
  String _selected = '';
  String _effort = '';
  bool _loading = true;
  String? _error;
  SharedPreferences? _prefs;
  final Map<String, List<String>> _favorites = {};
  final Map<String, List<String>> _recent = {};

  List<String> _listFor(String connection, String kind) {
    final map = kind == 'favorites' ? _favorites : _recent;
    return map.putIfAbsent(connection, () => _prefs?.getStringList('model_${kind}_$connection') ?? const []);
  }

  Future<void> _saveList(String connection, String kind) async {
    await _prefs?.setStringList('model_${kind}_$connection', _listFor(connection, kind));
  }

  void _toggleFavorite(String connection, String model) {
    final list = List<String>.from(_listFor(connection, 'favorites'));
    if (!list.remove(model)) list.insert(0, model);
    _favorites[connection] = list.take(50).toList();
    _saveList(connection, 'favorites');
    setState(() {});
  }

  void _remember(String connection, String model) {
    final list = List<String>.from(_listFor(connection, 'recent'))..remove(model);
    _recent[connection] = [model, ...list].take(8).toList();
    _saveList(connection, 'recent');
  }

  @override
  void initState() {
    super.initState();
    _selected = widget.model;
    _effort = widget.effort;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = widget.app.api;
    if (api == null) {
      setState(() {
        _loading = false;
        _error = 'Not connected';
      });
      return;
    }
    try {
      _prefs = await SharedPreferences.getInstance();
      final data = await api.workbenchGet('connections');
      final items = asList(data['items']).map(asMap).where((i) => strOf(i['id']) != 'current').toList();
      final active = strOf(data['active']);
      final loaded = <_Channel>[];
      for (final item in items) {
        final id = strOf(item['id']);
        final config = asMap(item['config']);
        final base = strOf(config['api_base']);
        final savedModel = strOf(config['model']);
        try {
          final reply = await api.models(connection: id);
          if (!mounted) return;
          if (reply.models.isEmpty && isOpenCodeGoBase(base)) {
            loaded.add(_Channel(
              id: id,
              name: strOf(item['name'], id),
              reply: ModelsReply(
                models: openCodeGoModels,
                current: savedModel,
                modelsScope: '',
                efforts: const {},
              ),
              error: tr(context, 'The key cannot list models (HTTP 403), so the built-in OpenCode Go list is shown.',
                  'Ключ не может получить список моделей (HTTP 403), поэтому показан встроенный список OpenCode Go.'),
            ));
          } else {
            loaded.add(_Channel(
              id: id,
              name: strOf(item['name'], id),
              reply: reply,
              error: reply.models.isEmpty
                  ? tr(context, 'No models returned. Check the key and API base.',
                      'Модели не получены. Проверь ключ и API base.')
                  : null,
            ));
          }
        } catch (e) {
          if (!mounted) return;
          // Show the broken channel instead of hiding it: otherwise an OpenCode
          // Go connection looks like it does not exist at all.
          loaded.add(_Channel(
            id: id,
            name: strOf(item['name'], id),
            reply: isOpenCodeGoBase(base)
                ? ModelsReply(
                    models: openCodeGoModels,
                    current: savedModel,
                    modelsScope: '',
                    efforts: const {},
                  )
                : const ModelsReply(models: [], current: '', modelsScope: '', efforts: {}),
            error: isOpenCodeGoBase(base)
                ? tr(context, 'The key cannot list models, so the built-in OpenCode Go list is shown. $e',
                    'Ключ не может получить список моделей, поэтому показан встроенный список OpenCode Go. $e')
                : '$e',
          ));
        }
      }
      if (!mounted) return;
      if (!loaded.any((c) => c.id == active) && (widget.app.models?.models.isNotEmpty ?? false)) {
        loaded.insert(0, _Channel(id: active, name: tr(context, 'Current', 'Текущее'), reply: widget.app.models!));
      }
      if (!mounted) return;
      setState(() {
        _channels = loaded;
        // A picker opened for a specific connection (Connections → Choose) must
        // open that channel, not whichever connection is globally active.
        final requested = loaded.where((c) => c.id == widget.connection).firstOrNull;
        _shown = requested?.id ??
            (loaded.where((c) => c.id == active).firstOrNull?.id ?? loaded.firstOrNull?.id);
        final shown = loaded.where((c) => c.id == _shown).firstOrNull;
        if (shown != null && shown.reply.models.isNotEmpty && !shown.reply.models.any((m) => m.id == _selected)) {
          _selected = shown.reply.current.isNotEmpty ? shown.reply.current : shown.reply.models.first.id;
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  _Channel? get _channel => _channels.where((c) => c.id == _shown).firstOrNull;

  List<String> _effortsFor(String model) {
    final own = _channel?.reply.efforts[model];
    if (own != null && own.isNotEmpty) return own;
    return widget.app.models?.efforts[model] ?? const [];
  }

  void _pick(ModelInfo model) {
    _remember(_shown ?? widget.connection, model.id);
    final efforts = _effortsFor(model.id);
    var effort = _effort;
    if (efforts.isNotEmpty && !efforts.contains(effort)) {
      effort = efforts.contains('high') ? 'high' : efforts.first;
    }
    Navigator.pop(context, ModelChoice(
      connection: _shown ?? widget.connection,
      model: model.id,
      effort: effort,
      label: model.label,
    ));
  }

  void _pickEffort(String effort) {
    setState(() => _effort = effort);
    if (_selected.isNotEmpty) _remember(_shown ?? widget.connection, _selected);
    final model = _channel?.reply.models.where((m) => m.id == _selected).firstOrNull;
    if (model != null) {
      Navigator.pop(context, ModelChoice(
        connection: _shown ?? widget.connection,
        model: model.id,
        effort: effort,
        label: model.label,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final shown = _channel;
    final query = _search.text.trim().toLowerCase();
    final models = (_channel?.reply.models ?? const <ModelInfo>[])
        .where((m) => query.isEmpty || m.id.toLowerCase().contains(query) || m.label.toLowerCase().contains(query))
        .toList();
    final efforts = _effortsFor(_selected);
    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.86,
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: p.hairline, width: 0.7),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 8, 2),
              child: Row(
                children: [
                  Expanded(child: Text(tr(context, 'Model', 'Модель'), style: context.text.headlineMedium)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  hintText: tr(context, 'Search models', 'Поиск моделей'),
                  filled: true,
                  fillColor: p.surfaceAlt,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Text(
                      _error == 'Not connected' ? tr(context, 'Not connected', 'Не подключено') : _error!,
                      style: context.text.bodySmall?.copyWith(color: p.danger),
                      textAlign: TextAlign.center),
                ),
              )
            else if (_channels.isEmpty)
              Expanded(
                child: Center(
                  child: Text(
                    tr(context, 'No models yet. Add a connection first.', 'Моделей пока нет. Сначала добавь подключение.'),
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                ),
              )
            else ...[
              if (_channels.length > 1)
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final channel in _channels)
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: Pressable(
                            onTap: () => setState(() {
                              _shown = channel.id;
                              if (channel.reply.models.isEmpty) {
                                _selected = '';
                              } else if (!channel.reply.models.any((m) => m.id == _selected)) {
                                _selected = channel.reply.current.isNotEmpty ? channel.reply.current : channel.reply.models.first.id;
                              }
                            }),
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: channel.id == _shown ? p.ink : p.surfaceAlt,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                channel.name,
                                style: context.text.labelSmall?.copyWith(
                                  color: channel.id == _shown ? p.bg : p.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              if (shown != null && (_listFor(shown.id, 'favorites').isNotEmpty || _listFor(shown.id, 'recent').isNotEmpty))
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final id in {..._listFor(shown.id, 'favorites'), ..._listFor(shown.id, 'recent')})
                        if (shown.reply.models.any((m) => m.id == id))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Pressable(
                              onTap: () {
                                final model = shown.reply.models.firstWhere((m) => m.id == id);
                                _pick(model);
                              },
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(horizontal: 11),
                                decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
                                child: Row(
                                  children: [
                                    if (_listFor(shown.id, 'favorites').contains(id))
                                      Icon(Icons.star_rounded, size: 12, color: p.accent),
                                    if (_listFor(shown.id, 'favorites').contains(id)) const SizedBox(width: 4),
                                    Text(id, style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 9.5)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Expanded(
                child: shown?.error != null && models.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            '${tr(context, 'Could not load models for', 'Не удалось загрузить модели для')} ${shown!.name}:\n${shown.error}',
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall?.copyWith(color: p.danger),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          if (shown?.error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                              child: Text(
                                shown!.error!,
                                style: context.text.labelSmall?.copyWith(color: p.warning, height: 1.35),
                              ),
                            ),
                          Expanded(
                            child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.75,
                  ),
                  itemCount: models.length,
                  itemBuilder: (context, index) {
                    final model = models[index];
                    final active = model.id == _selected;
                    return Pressable(
                      onTap: () => _pick(model),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(13, 11, 11, 11),
                        decoration: BoxDecoration(
                          color: active ? p.accentSoft : p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: active ? p.accent : p.hairline, width: active ? 1 : 0.7),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    model.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                  onPressed: () => _toggleFavorite(shown?.id ?? widget.connection, model.id),
                                  icon: Icon(
                                    _listFor(shown?.id ?? widget.connection, 'favorites').contains(model.id)
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    size: 15,
                                    color: _listFor(shown?.id ?? widget.connection, 'favorites').contains(model.id)
                                        ? p.accent
                                        : p.faint,
                                  ),
                                ),
                                if (active) Icon(Icons.check_rounded, size: 16, color: p.accent),
                              ],
                            ),
                            const Spacer(),
                            if (model.description.isNotEmpty || model.label != model.id)
                              Text(
                                model.description.isNotEmpty ? model.description : model.id,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelSmall?.copyWith(color: p.faint, fontSize: 9.5, height: 1.3),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                          ),
                        ],
                      ),
              ),
              if (efforts.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Text(tr(context, 'Thinking', 'Мышление'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final e in efforts)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Pressable(
                                    onTap: () => _pickEffort(e),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: e == _effort ? p.ink : p.surfaceAlt,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(e, style: context.text.labelSmall?.copyWith(color: e == _effort ? p.bg : p.muted)),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ConnectionsScreen()));
                  },
                  icon: const Icon(Icons.tune_rounded, size: 15),
                  label: Text(tr(context, 'Manage connections', 'Управление подключениями')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

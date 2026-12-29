import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<SearchHit> _hits = const [];
  List<ProjectGroup> _projects = const [];
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 260), _search);
  }

  Future<void> _search() async {
    final generation = ++_generation;
    final q = _controller.text.trim();
    if (q.isEmpty) {
      setState(() {
        _hits = const [];
        _projects = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    final app = context.read<AppState>();
    final api = app.api;
    if (api == null) {
      setState(() {
        _loading = false;
        _error = tr(context, 'Not connected', 'Нет подключения');
        _hits = const [];
        _projects = const [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _hits = const [];
      _projects = const [];
    });
    try {
      final result = await api.search(q, cwd: app.overview?.cwd);
      if (!mounted || generation != _generation || !identical(app.api, api)) return;
      setState(() {
        _hits = result.hits;
        _projects = result.projects;
      });
    } catch (e) {
      if (mounted && generation == _generation && identical(app.api, api)) {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted && generation == _generation && identical(app.api, api)) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 14, 8),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      style: context.text.bodyLarge?.copyWith(fontSize: 16),
                      decoration: InputDecoration(hintText: tr(context, 'Search conversations', 'Поиск разговоров')),
                    ),
                  ),
                  if (_loading) SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
                ],
              ),
            ),
            Divider(color: p.hairline, height: 1),
            Expanded(
              child: _error != null
                  ? EmptyView(icon: Icons.error_outline_rounded, title: tr(context, 'Search failed', 'Поиск не удался'), message: _error)
                  : _hits.isEmpty && _projects.isEmpty
                      ? EmptyView(
                          icon: Icons.search_rounded,
                          title: _controller.text.isEmpty
                              ? tr(context, 'Search everything', 'Поиск по всему')
                              : tr(context, 'Nothing found', 'Ничего не найдено'),
                          message: _controller.text.isEmpty
                              ? tr(context, 'Conversation titles, projects and what was said inside them.',
                                  'Названия разговоров, проекты и содержимое сообщений.')
                              : tr(context, 'Try another word, or a project name.', 'Попробуй другое слово или название проекта.'),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          children: [
                            if (_projects.isNotEmpty) ...[
                              Text(tr(context, 'Projects', 'Проекты'),
                                  style: context.text.labelSmall?.copyWith(color: p.faint, letterSpacing: 0.8)),
                              const SizedBox(height: 8),
                              ..._projects.map((project) => Pressable(
                                    onTap: () async {
                                      Navigator.pop(context, project);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      child: Row(
                                        children: [
                                          Icon(Icons.folder_outlined, size: 17, color: p.muted),
                                          const SizedBox(width: 10),
                                          Expanded(child: Text(project.name, style: context.text.bodyMedium)),
                                          Text('${project.count}', style: context.text.labelSmall?.copyWith(color: p.faint)),
                                        ],
                                      ),
                                    ),
                                  )),
                              const SizedBox(height: 16),
                            ],
                            ..._hits.map((hit) => _HitTile(
                                  hit: hit,
                                  onTap: () async {
                                    final row = hit.session;
                                    Navigator.pop(context, row);
                                  },
                                )),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HitTile extends StatelessWidget {
  const _HitTile({required this.hit, required this.onTap});
  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(9)),
              child: Icon(Icons.chat_bubble_outline_rounded, size: 14, color: p.muted),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(hit.session.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      Text(relativeTime(hit.session.asked ?? hit.session.updated), style: context.text.labelSmall?.copyWith(color: p.faint)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hit.line.isNotEmpty
                        ? hit.line
                        : tr(context, '${hit.session.project} · ${hit.session.calls} turns',
                            '${hit.session.project} · ${hit.session.calls} сообщ.'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 11, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

class AdvancedScreen extends StatefulWidget {
  const AdvancedScreen({super.key});

  @override
  State<AdvancedScreen> createState() => _AdvancedScreenState();
}

class _AdvancedScreenState extends State<AdvancedScreen> {
  final _model = TextEditingController();
  String? _provider;
  String? _effort;
  List<String> _providers = const [];
  Map<String, dynamic> _values = const {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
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
      final data = await api.workbenchGet('advanced');
      if (!mounted) return;
      final values = asMap(data['values']);
      final defaults = asMap(data['defaults']);
      final models = asMap(defaults['models']);
      final provider = strOf(values['provider']);
      setState(() {
        _values = values;
        _providers = asList(data['providers']).map((e) => '$e').toList();
        _provider = _providers.contains(provider) ? provider : null;
        _effort = strOf(values['reasoning_effort']).isEmpty ? null : strOf(values['reasoning_effort']);
        final known = strOf(values['model']);
        _model.text = known.isNotEmpty ? known : strOf(models[_provider ?? '']);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final api = context.read<AppState>().api;
    if (api == null) return;
    setState(() => _saving = true);
    try {
      await api.workbenchAction('advanced', {
        'values': {
          if (_provider != null) 'provider': _provider,
          if (_model.text.trim().isNotEmpty) 'model': _model.text.trim(),
          if (_effort != null) 'reasoning_effort': _effort,
        },
      });
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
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
              padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 2),
                  Text('Defaults', style: context.text.headlineMedium),
                  const Spacer(),
                  TextButton(onPressed: _saving || _loading ? null : _save, child: const Text('Save')),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : _error != null
                      ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                          children: [
                            Text('New conversations start with these settings. Existing conversations keep theirs.',
                                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.45)),
                            const SizedBox(height: 20),
                            DropdownButtonFormField<String>(
                              initialValue: _provider,
                              decoration: _decoration(context, 'Provider'),
                              items: [
                                for (final provider in _providers)
                                  DropdownMenuItem(value: provider, child: Text(provider)),
                              ],
                              onChanged: (value) => setState(() => _provider = value),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _model,
                              decoration: _decoration(context, 'Model ID'),
                              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: p.ink),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              initialValue: _effort,
                              decoration: _decoration(context, 'Reasoning effort'),
                              items: [
                                for (final effort in ['low', 'medium', 'high'])
                                  DropdownMenuItem(value: effort, child: Text(effort)),
                              ],
                              onChanged: (value) => setState(() => _effort = value),
                            ),
                            const SizedBox(height: 18),
                            if (_values.isNotEmpty)
                              Text(
                                'Other advanced options are kept as they are: ${_values.keys.where((k) => !{'provider', 'model', 'reasoning_effort'}.contains(k)).join(', ')}',
                                style: context.text.labelSmall?.copyWith(color: p.faint, height: 1.4),
                              ),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoration(BuildContext context, String label) {
    final p = context.colors;
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: p.surfaceAlt,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );
  }
}

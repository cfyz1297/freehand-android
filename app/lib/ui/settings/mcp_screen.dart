import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../common/controlled_dialog.dart';
import '../common/empty_view.dart';
import '../common/pressable.dart';

class McpScreen extends StatelessWidget {
  const McpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = context.colors;
    final settings = app.settings;
    final rows = asList(settings?.mcp).map(asMap).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('MCP servers'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
        actions: [
          IconButton(
            onPressed: () => _add(context, app),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add a server',
          ),
        ],
      ),
      body: rows.isEmpty
          ? const EmptyView(
              icon: Icons.hub_outlined,
              title: 'No MCP servers',
              message: 'Connect tools over stdio or HTTP. A server is listed here and offered to the model.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              itemCount: rows.length,
              separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
              itemBuilder: (context, index) {
                final row = rows[index];
                final target = strOf(row['target']);
                return Pressable(
                  onTap: () => _tools(context, app, strOf(row['name'])),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(9)),
                          child: Icon(Icons.hub_outlined, size: 15, color: p.muted),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strOf(row['name']), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                              if (target.isNotEmpty)
                                Text(target, maxLines: 2, overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9.5, color: p.faint)),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _remove(context, app, strOf(row['name'])),
                          icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.danger),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _tools(BuildContext context, AppState app, String name) async {
    final p = context.colors;
    final api = app.api;
    if (api == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text('$name tools', style: context.text.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: api.mcpTools(name),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                  }
                  if (snapshot.hasError) {
                    return EmptyView(icon: Icons.hub_outlined, title: 'Could not reach this server', message: '${snapshot.error}');
                  }
                  final tools = snapshot.data ?? const <Map<String, dynamic>>[];
                  if (tools.isEmpty) {
                    return const EmptyView(icon: Icons.handyman_outlined, title: 'No tools', message: 'The server is connected but exposes no tools.');
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: tools.length,
                    separatorBuilder: (_, __) => Divider(color: p.hairline, height: 1),
                    itemBuilder: (context, index) {
                      final tool = tools[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(strOf(tool['name']), style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, fontWeight: FontWeight.w700, color: p.ink)),
                            if (strOf(tool['description']).isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(strOf(tool['description']), style: context.text.bodySmall?.copyWith(color: p.muted)),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _remove(BuildContext context, AppState app, String name) async {
    final p = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Remove $name?', style: context.text.headlineSmall),
        content: Text('The server is only removed from Freehand\'s settings; nothing is installed.',
            style: context.text.bodySmall?.copyWith(color: p.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await app.api?.mcpRemove(name);
    await app.refresh();
  }

  Future<void> _add(BuildContext context, AppState app) async {
    final p = context.colors;
    final name = TextEditingController();
    final command = TextEditingController();
    final url = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ControlledDialog(
        controllers: [name, command, url],
        child: AlertDialog(
          backgroundColor: p.bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('Add an MCP server', style: context.text.headlineSmall),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(context, name, 'Name', 'my-tools'),
                const SizedBox(height: 8),
                _field(context, command, 'Command (stdio)', 'npx -y @modelcontextprotocol/server-filesystem'),
                const SizedBox(height: 8),
                _field(context, url, 'or HTTP URL', 'https://example.com/mcp'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.bg),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    final values = (name.text.trim(), command.text.trim(), url.text.trim());
    if (result != true) return;
    try {
      await app.api?.mcpAdd(
        name: values.$1,
        commandLine: values.$2.isEmpty ? null : values.$2,
        url: values.$3.isEmpty ? null : values.$3,
      );
      await app.refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _field(BuildContext context, TextEditingController controller, String hint, String example) {
    final p = context.colors;
    return TextField(
      controller: controller,
      autocorrect: false,
      style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12),
      decoration: InputDecoration(
        hintText: '$hint · $example',
        filled: true,
        fillColor: p.surfaceAlt,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      ),
    );
  }
}

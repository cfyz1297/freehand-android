import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/server_url.dart';
import '../../state/app_state.dart';
import 'controlled_dialog.dart';

Future<void> showConnectServerSheet(BuildContext context) async {
  final state = context.read<AppState>();
  final url = TextEditingController();
  final token = TextEditingController();
  final formKey = GlobalKey<FormState>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      var busy = false;
      String? error;
      return ControlledDialog(
        controllers: [url, token],
        child: StatefulBuilder(builder: (context, setState) {
        final p = context.colors;
        return Padding(
          padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(color: p.hairline, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 20),
                Text(tr(context, 'Connect to Freehand', 'Подключиться к Freehand'), style: context.text.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  tr(context, 'Use a Freehand server on this phone, a computer or a VPS. The address is printed by `freehand web`.',
                      'Используй сервер Freehand на телефоне, компьютере или VPS. Адрес печатает команда `freehand web`.'),
                  style: context.text.bodyMedium?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: url,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'http://127.0.0.1:4096',
                    filled: true,
                  ).copyWith(filled: true, fillColor: p.surfaceAlt, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
                  validator: (v) {
                    try {
                      parseServerUrl(v ?? '');
                      return null;
                    } on FormatException catch (e) {
                      return e.message;
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: token,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: tr(context, 'Token', 'Токен'),
                    filled: true,
                    fillColor: p.surfaceAlt,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? tr(context, 'Paste the token', 'Вставь токен') : null,
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: context.text.bodySmall?.copyWith(color: p.danger)),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setState(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            await state.connectManual(url.text.trim(), token.text.trim());
                            if (context.mounted) Navigator.pop(context);
                          } catch (e) {
                            setState(() {
                              busy = false;
                              error = '$e';
                            });
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.bg,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  child: busy
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.bg))
                      : Text(tr(context, 'Connect', 'Подключиться')),
                ),
              ],
            ),
          ),
        );
        }),
      );
    },
  );
}

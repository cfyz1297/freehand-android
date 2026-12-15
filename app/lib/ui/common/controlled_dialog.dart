import 'package:flutter/material.dart';

/// Keeps text controllers alive until the dialog route finishes its exit animation.
class ControlledDialog extends StatefulWidget {
  const ControlledDialog({super.key, required this.controllers, required this.child});

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<ControlledDialog> createState() => _ControlledDialogState();
}

class _ControlledDialogState extends State<ControlledDialog> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

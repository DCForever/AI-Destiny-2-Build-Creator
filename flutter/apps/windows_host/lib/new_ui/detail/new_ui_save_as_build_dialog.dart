import 'package:flutter/material.dart';

import '../theme/new_ui_button_style.dart';
import '../theme/new_ui_tokens.dart';

/// Result of the Save as build (promote) rename dialog.
class SaveAsBuildDialogResult {
  const SaveAsBuildDialogResult({this.newName});

  /// Trimmed name, or null to keep the current backup name.
  final String? newName;
}

/// Optional rename before promoting an auto-backup to a user build.
Future<SaveAsBuildDialogResult?> showSaveAsBuildDialog({
  required BuildContext context,
  required String currentName,
}) {
  return showDialog<SaveAsBuildDialogResult>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => SaveAsBuildDialog(currentName: currentName),
  );
}

class SaveAsBuildDialog extends StatefulWidget {
  const SaveAsBuildDialog({
    super.key,
    required this.currentName,
  });

  final String currentName;

  @override
  State<SaveAsBuildDialog> createState() => _SaveAsBuildDialogState();
}

class _SaveAsBuildDialogState extends State<SaveAsBuildDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    Navigator.of(context).pop(
      SaveAsBuildDialogResult(
        newName: trimmed.isEmpty ? null : trimmed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return AlertDialog(
      key: const Key('new_ui_save_as_build_dialog'),
      backgroundColor: tokens.panelRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: tokens.hairlineStrong),
      ),
      title: Text(
        'Save as build',
        style: TextStyle(
          color: tokens.foreground,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Keep this auto-backup as a regular build. Notes, variants, '
              'tags, and synergies stay. Optionally rename it.',
              style: TextStyle(color: tokens.muted, fontSize: 12.5, height: 1.35),
            ),
            const SizedBox(height: NewUiTokens.spaceMd),
            TextField(
              key: const Key('new_ui_save_as_build_name_field'),
              controller: _controller,
              autofocus: true,
              style: TextStyle(color: tokens.foreground, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Build name',
                labelStyle: TextStyle(color: tokens.muted, fontSize: 12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: tokens.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: tokens.signal),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('new_ui_save_as_build_cancel'),
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: tokens.muted),
          child: Text(
            'Cancel',
            style: newUiButtonLabelStyle(context, color: tokens.muted),
          ),
        ),
        FilledButton(
          key: const Key('new_ui_save_as_build_confirm'),
          onPressed: _submit,
          style: newUiFilledButtonStyle(
            context,
            background: tokens.signal,
            foreground: tokens.panel,
          ),
          child: Text(
            'Save as build',
            style: newUiButtonLabelStyle(context, color: tokens.panel),
          ),
        ),
      ],
    );
  }
}

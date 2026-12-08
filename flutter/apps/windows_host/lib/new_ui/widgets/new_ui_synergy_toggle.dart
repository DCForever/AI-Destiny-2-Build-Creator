import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';

/// Readable synergy on/off control (mockup text button, no icon font).
class NewUiSynergyToggle extends StatelessWidget {
  const NewUiSynergyToggle({
    super.key,
    required this.on,
    required this.onPressed,
    this.onLabel = 'Synergy on',
    this.offLabel = 'Synergy off',
  });

  final bool on;
  final VoidCallback onPressed;
  final String onLabel;
  final String offLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            on ? onLabel : offLabel,
            style: TextStyle(
              color: on ? tokens.signal : tokens.muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

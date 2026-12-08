import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';

class NewUiExoticRow extends StatelessWidget {
  const NewUiExoticRow({
    super.key,
    required this.armor,
    required this.weapon,
    required this.armorIcon,
    required this.weaponIcon,
  });

  final String armor;
  final String weapon;
  final String? armorIcon;
  final String? weaponIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: NewUiExoticTile(
            label: 'EXOTIC ARMOR',
            name: armor,
            iconPath: armorIcon,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: NewUiExoticTile(
            label: 'EXOTIC WEAPON',
            name: weapon,
            iconPath: weaponIcon,
          ),
        ),
      ],
    );
  }
}

class NewUiExoticTile extends StatelessWidget {
  const NewUiExoticTile({
    super.key,
    required this.label,
    required this.name,
    required this.iconPath,
  });

  final String label;
  final String name;
  final String? iconPath;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final trimmed = name.trim();
    final empty = trimmed.isEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: tokens.panel,
        border: Border(
          left: BorderSide(
            color: const Color(0xFFCEAE33).withValues(alpha: empty ? 0.3 : 0.9),
            width: 2,
          ),
          top: BorderSide(color: tokens.hairline),
          right: BorderSide(color: tokens.hairline),
          bottom: BorderSide(color: tokens.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: tokens.muted,
              fontSize: 9.5,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              if (iconPath != null && iconPath!.isNotEmpty) ...[
                BungieContentIcon(
                  pathOrUrl: iconPath!,
                  size: 14,
                  fallback: const SizedBox.shrink(),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  empty ? '—' : trimmed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: empty ? tokens.muted : tokens.foreground,
                    fontSize: 12.5,
                    fontWeight: empty ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class NewUiSetChip extends StatelessWidget {
  const NewUiSetChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: tokens.panel,
        border: Border.all(color: tokens.hairline),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(color: tokens.muted, fontSize: 11.5),
      ),
    );
  }
}

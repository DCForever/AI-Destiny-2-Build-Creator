import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_bungie_icon.dart';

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
        const SizedBox(width: NewUiTokens.spaceSm),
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
      padding: const EdgeInsets.symmetric(
        horizontal: NewUiTokens.spaceSm,
        vertical: NewUiTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: tokens.panel,
        border: Border(
          left: BorderSide(
            color: const Color(0xFFCEAE33).withValues(alpha: empty ? 0.25 : 0.85),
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
              fontSize: 9,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 1),
          Row(
            children: [
              if (iconPath != null && iconPath!.isNotEmpty) ...[
                NewUiBungieIcon(
                  key: Key(
                    'new_ui_exotic_tile_icon_${label.toLowerCase().replaceAll(' ', '_')}',
                  ),
                  pathOrUrl: iconPath,
                  size: 12,
                  semanticLabel: trimmed,
                  fallback: const SizedBox.shrink(),
                ),
                const SizedBox(width: NewUiTokens.spaceXs),
              ],
              Expanded(
                child: Text(
                  empty ? '—' : trimmed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: empty ? tokens.muted : tokens.foreground,
                    fontSize: 11.5,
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
      padding: const EdgeInsets.symmetric(
        horizontal: NewUiTokens.spaceSm,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: tokens.panel,
        border: Border.all(color: tokens.hairline),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(color: tokens.muted, fontSize: 10.5),
      ),
    );
  }
}

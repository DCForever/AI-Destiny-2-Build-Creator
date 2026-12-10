import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_page_place_mods.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_bungie_icon.dart';
import 'subclass_plug_presentation.dart';

/// Whether [modsBySlot] has any non-empty mod labels.
bool hasAnyArmorMods(Map<String, List<String>> modsBySlot) {
  for (final list in modsBySlot.values) {
    for (final m in list) {
      if (m.trim().isNotEmpty) return true;
    }
  }
  return false;
}

/// Slot-grouped armor mods grid for the Subclass detail tab.
class NewUiSubclassArmorModsSection extends StatelessWidget {
  const NewUiSubclassArmorModsSection({
    super.key,
    required this.modsBySlot,
  });

  final Map<String, List<String>> modsBySlot;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final general = _trimmedMods(modsBySlot['general']);
    final showGeneral = general.isNotEmpty;
    return Column(
      key: const Key('new_ui_subclass_armor_mods'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ARMOR MODS',
          style: TextStyle(
            color: tokens.foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 720;
            final columns = <Widget>[
              for (final wire in kArmorModSlotWireOrder)
                _ModSlotColumn(
                  key: Key('new_ui_subclass_mod_slot_$wire'),
                  slotWire: wire,
                  label: kArmorModSlotLabels[wire] ?? wire,
                  mods: _trimmedMods(modsBySlot[wire]),
                ),
              if (showGeneral)
                _ModSlotColumn(
                  key: const Key('new_ui_subclass_mod_slot_general'),
                  slotWire: 'general',
                  label: kArmorModSlotLabels['general']!,
                  mods: general,
                ),
            ];
            if (narrow) {
              return Wrap(
                spacing: NewUiTokens.spaceSm,
                runSpacing: NewUiTokens.spaceSm,
                children: [
                  for (final col in columns)
                    SizedBox(
                      width: (constraints.maxWidth - NewUiTokens.spaceSm) / 2,
                      child: col,
                    ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < columns.length; i++) ...[
                  if (i > 0) const SizedBox(width: NewUiTokens.spaceSm),
                  Expanded(child: columns[i]),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ModSlotColumn extends StatelessWidget {
  const _ModSlotColumn({
    super.key,
    required this.slotWire,
    required this.label,
    required this.mods,
  });

  final String slotWire;
  final String label;
  final List<String> mods;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(NewUiTokens.spaceSm),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairlineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: tokens.muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: NewUiTokens.spaceXs),
          if (mods.isEmpty)
            Text(
              'No mods',
              key: Key('new_ui_subclass_mod_slot_${slotWire}_empty'),
              style: TextStyle(
                color: tokens.muted,
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            for (var i = 0; i < mods.length; i++) ...[
              if (i > 0) const SizedBox(height: NewUiTokens.spaceXs),
              _ModChip(
                key: Key('new_ui_subclass_mod_${slotWire}_$i'),
                keyPrefix: 'new_ui_subclass_mod_$slotWire',
                index: i,
                plug: SubclassPlugPresentation(name: mods[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _ModChip extends StatelessWidget {
  const _ModChip({
    super.key,
    required this.keyPrefix,
    required this.index,
    required this.plug,
  });

  final String keyPrefix;
  final int index;
  final SubclassPlugPresentation plug;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final iconPath = plug.iconPath?.trim();
    final hasIcon = iconPath != null && iconPath.isNotEmpty;
    final description = plug.description.trim();
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.hairlineStrong),
        color: tokens.panelRaised,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasIcon) ...[
                NewUiBungieIcon(
                  key: Key('${keyPrefix}_icon_$index'),
                  pathOrUrl: iconPath,
                  size: 14,
                  semanticLabel: plug.name,
                  fallback: Text(
                    plug.name.isNotEmpty ? plug.name[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  plug.name,
                  style: TextStyle(color: tokens.foreground, fontSize: 10.5),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              description,
              key: Key('${keyPrefix}_desc_$index'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.muted,
                fontSize: 9,
                height: 1.25,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

List<String> _trimmedMods(List<String>? raw) {
  if (raw == null || raw.isEmpty) return const [];
  return [
    for (final m in raw)
      if (m.trim().isNotEmpty) m.trim(),
  ];
}

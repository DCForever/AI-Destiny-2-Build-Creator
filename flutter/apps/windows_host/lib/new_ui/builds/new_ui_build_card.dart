import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_derived_name.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../../builds_mock/builds_mock_presentation.dart';
import '../theme/new_ui_tokens.dart';
import 'new_ui_exotic_tiles.dart';
import 'new_ui_focus_stat_chip.dart';
import 'new_ui_focus_stats.dart';
import 'new_ui_status_badge.dart';
import 'new_ui_subclass_chip.dart';

/// New-UI browse card: exotic tiles + loop + set chips + focus-stat chips.
/// Replaces ARMOR / WEAPONS / STATS tables on the legacy loadout card.
class NewUiBuildCard extends StatelessWidget {
  const NewUiBuildCard({
    super.key,
    required this.loadout,
    required this.derivedName,
    this.selected = false,
    this.onSelect,
    this.compact = false,
    this.fillInPlan,
    this.exoticArmorIconPath,
    this.exoticWeaponIconPath,
    this.armorItemsForProposedSets = const [],
    this.setBonusKeyByItemHash = const {},
    this.readinessRows = const [],
  });

  final MockBuild loadout;
  final BuildsMockDerivedName derivedName;
  final bool selected;
  final VoidCallback? onSelect;
  final bool compact;
  final FillInSavedBuildPlan? fillInPlan;
  final String? exoticArmorIconPath;
  final String? exoticWeaponIconPath;
  final List<FillInInventoryItem> armorItemsForProposedSets;
  final Map<int, String> setBonusKeyByItemHash;
  final List<MockSetReadiness> readinessRows;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final focus = selectNewUiFocusStats(loadout.stats);
    final bonuses = displaySetBonusesFor(
      loadout,
      plan: fillInPlan,
      armorItems: armorItemsForProposedSets,
      setBonusKeyByItemHash: setBonusKeyByItemHash,
    );
    final status = resolveNewUiBuildStatus(
      build: loadout,
      fillInPlan: fillInPlan,
      readinessRows: readinessRows,
    );
    final loop = loadout.loop.trim();
    final creator = (loadout.creator ?? '').trim();
    final title = newUiBuildCardTitle(loadout, derivedName);
    final border = selected
        ? tokens.signal.withValues(alpha: 0.55)
        : tokens.hairline;

    return Material(
      key: Key('new_ui_build_card_${loadout.id}'),
      color: tokens.panelRaised,
      child: InkWell(
        onTap: onSelect,
        child: Semantics(
          button: true,
          selected: selected,
          label: title,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(2),
            ),
            padding: EdgeInsets.all(compact ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  title: title,
                  loadout: loadout,
                  derivedName: derivedName,
                  status: status,
                  compact: compact,
                ),
                const SizedBox(height: 10),
                NewUiExoticRow(
                  armor: loadout.exoticArmor,
                  weapon: loadout.exoticWeapon,
                  armorIcon: exoticArmorIconPath,
                  weaponIcon: exoticWeaponIconPath,
                ),
                if (loop.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    loop,
                    key: Key('new_ui_loop_${loadout.id}'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
                if (bonuses.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final b in bonuses)
                        NewUiSetChip(label: '${b.pieces}pc ${b.setName}'),
                    ],
                  ),
                ],
                if (focus.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    key: Key('new_ui_focus_row_${loadout.id}'),
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final s in focus)
                        NewUiFocusStatChip(
                          label: s.label,
                          value: s.value,
                        ),
                    ],
                  ),
                ],
                const Spacer(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        creator.isEmpty ? derivedName.sourceName : creator,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    NewUiSubclassChip(subclass: loadout.subclass),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Card title matches the mockup: "Exotic armor + Exotic weapon".
String newUiBuildCardTitle(MockBuild loadout, BuildsMockDerivedName derived) {
  final armor = loadout.exoticArmor.trim();
  final weapon = loadout.exoticWeapon.trim();
  if (armor.isNotEmpty && weapon.isNotEmpty) return '$armor + $weapon';
  if (armor.isNotEmpty) return armor;
  if (weapon.isNotEmpty) return weapon;
  final text = derived.text.trim();
  if (text.isNotEmpty) return text;
  return derived.sourceName;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.loadout,
    required this.derivedName,
    required this.status,
    required this.compact,
  });

  final String title;
  final MockBuild loadout;
  final BuildsMockDerivedName derivedName;
  final NewUiBuildStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final visual = officialElementVisual(loadout.subclass);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (visual != null)
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 2),
            child: DestinyOfficialIcon(
              visual: visual,
              size: compact ? 16 : 18,
              semanticLabel: loadout.subclass,
            ),
          )
        else
          Container(
            width: compact ? 16 : 18,
            height: compact ? 16 : 18,
            margin: const EdgeInsets.only(right: 8, top: 2),
            color: tokens.hairlineStrong,
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                derivedName.sourceName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        NewUiStatusBadge(status: status),
      ],
    );
  }
}

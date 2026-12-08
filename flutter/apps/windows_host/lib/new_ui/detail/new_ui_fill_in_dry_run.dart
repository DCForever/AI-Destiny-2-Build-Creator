import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../../builds_mock/builds_mock_models.dart';
import 'new_ui_equipment_slot_label.dart';
import 'new_ui_fill_in_drawer.dart';

/// Build dry-run steps grouped like mockup 03-optimize (Sets → Stats →
/// Weapons → Aspects/fragments/mods).
///
/// Never invents piece names — empty inputs yield honest skip/keep markers
/// from the current build / plan / optional diffs only.
List<NewUiFillInDryRunStep> newUiFillInDryRunSteps({
  required MockBuild build,
  FillInSavedBuildPlan? plan,
  List<FillInSlotDiff> diffs = const [],
  bool rankBySynergy = false,
}) {
  if (diffs.isNotEmpty) {
    return _stepsFromDiffs(diffs, rankBySynergy: rankBySynergy);
  }

  final rows = plan?.rows ?? const <FillInSavedSlotRow>[];
  if (rows.isNotEmpty) {
    return _stepsFromPlanRows(rows, rankBySynergy: rankBySynergy);
  }

  return _emptyPlanSteps(build: build, rankBySynergy: rankBySynergy);
}

List<NewUiFillInDryRunStep> _emptyPlanSteps({
  required MockBuild build,
  required bool rankBySynergy,
}) {
  final hasSets = build.setBonuses.any((b) => b.pieces > 0);
  final hasStats = build.stats.isNotEmpty;
  final weaponHeld = [
    for (final s in build.slots)
      if (_isWeaponSlot(s.slot) && s.pieceName.trim().isNotEmpty) s,
  ];

  return [
    NewUiFillInDryRunStep(
      title: 'Sets',
      why: hasSets
          ? (rankBySynergy
              ? 'Sets already on the build. Synergy on: Fill In may refine '
                  'them when you Apply.'
              : 'Sets already on the build. Synergy off: kept as listed '
                  'until a Fill In plan runs.')
          : (rankBySynergy
              ? 'No Fill In plan yet. Synergy on: Fill In picks sets that '
                  'fit the loop when you Apply.'
              : 'No sets in the link. Synergy off: Fill In needs sets or '
                  'stat targets in the link.'),
      items: [
        if (hasSets)
          for (final b in build.setBonuses)
            if (b.pieces > 0)
              NewUiFillInDryRunItem(
                marker: NewUiFillInDryRunMarker.keep,
                text: '${b.pieces}pc ${b.setName}'.trim(),
                detail: b.text,
              )
        else
          const NewUiFillInDryRunItem(
            marker: NewUiFillInDryRunMarker.skip,
            text: 'Nothing to fill',
            detail: 'no set goal',
          ),
      ],
    ),
    NewUiFillInDryRunStep(
      title: rankBySynergy ? 'Stats that fit the loop' : 'Stats',
      why: hasStats
          ? (rankBySynergy
              ? 'Current draft stats. Targets follow the loop when Fill In '
                  'runs.'
              : 'Current draft stats. No separate Fill In plan yet.')
          : (rankBySynergy
              ? 'Targets follow the loop when Fill In runs; none planned yet.'
              : 'No stat targets in the link.'),
      items: [
        if (hasStats)
          for (final s in build.stats)
            NewUiFillInDryRunItem(
              marker: NewUiFillInDryRunMarker.keep,
              text: '${mockStatLabel(s.id)}: ${s.value}',
            )
        else
          const NewUiFillInDryRunItem(
            marker: NewUiFillInDryRunMarker.skip,
            text: 'Nothing to fill',
            detail: 'no stat goal',
          ),
      ],
    ),
    NewUiFillInDryRunStep(
      title: 'Weapons',
      why: weaponHeld.isEmpty
          ? 'No weapons planned yet.'
          : 'Weapons already on the build draft.',
      items: [
        if (weaponHeld.isEmpty)
          const NewUiFillInDryRunItem(
            marker: NewUiFillInDryRunMarker.skip,
            text: 'Left as is',
          )
        else
          for (final s in weaponHeld)
            NewUiFillInDryRunItem(
              marker: NewUiFillInDryRunMarker.keep,
              text: '${s.slot}: ${s.pieceName.trim()}',
            ),
      ],
    ),
    const NewUiFillInDryRunStep(
      title: 'Aspects, fragments and mods',
      items: [
        NewUiFillInDryRunItem(
          marker: NewUiFillInDryRunMarker.skip,
          text: 'Left as is',
        ),
      ],
    ),
  ];
}

List<NewUiFillInDryRunStep> _stepsFromPlanRows(
  List<FillInSavedSlotRow> rows, {
  required bool rankBySynergy,
}) {
  final armor = <FillInSavedSlotRow>[];
  final weapons = <FillInSavedSlotRow>[];
  final other = <FillInSavedSlotRow>[];
  for (final r in rows) {
    final wire = r.slotWire.trim().toLowerCase();
    if (_weaponWires.contains(wire)) {
      weapons.add(r);
    } else if (_armorWires.contains(wire)) {
      armor.add(r);
    } else {
      other.add(r);
    }
  }

  List<NewUiFillInDryRunItem> itemsFor(List<FillInSavedSlotRow> list) {
    if (list.isEmpty) {
      return const [
        NewUiFillInDryRunItem(
          marker: NewUiFillInDryRunMarker.skip,
          text: 'Left as is',
        ),
      ];
    }
    return [
      for (final r in list)
        NewUiFillInDryRunItem(
          marker: _markerForState(r.state),
          text: _rowLabel(r),
        ),
    ];
  }

  return [
    NewUiFillInDryRunStep(
      title: 'Sets',
      why: rankBySynergy
          ? 'Sets from the saved Fill In plan.'
          : 'Armor rows from the saved Fill In plan.',
      items: itemsFor(armor),
    ),
    NewUiFillInDryRunStep(
      title: rankBySynergy ? 'Stats that fit the loop' : 'Stats',
      why: 'Stat targets come from the plan / Optimize path when present.',
      items: const [
        NewUiFillInDryRunItem(
          marker: NewUiFillInDryRunMarker.skip,
          text: 'Left as is',
          detail: 'no separate stat rows in the plan',
        ),
      ],
    ),
    NewUiFillInDryRunStep(
      title: 'Weapons',
      items: itemsFor(weapons),
    ),
    NewUiFillInDryRunStep(
      title: 'Aspects, fragments and mods',
      items: itemsFor(other),
    ),
  ];
}

List<NewUiFillInDryRunStep> _stepsFromDiffs(
  List<FillInSlotDiff> diffs, {
  required bool rankBySynergy,
}) {
  final armor = <FillInSlotDiff>[];
  final weapons = <FillInSlotDiff>[];
  final other = <FillInSlotDiff>[];
  for (final d in diffs) {
    if (EquipmentSlot.weaponSlots.contains(d.slot)) {
      weapons.add(d);
    } else if (EquipmentSlot.armorSlots.contains(d.slot)) {
      armor.add(d);
    } else {
      other.add(d);
    }
  }

  List<NewUiFillInDryRunItem> itemsFor(List<FillInSlotDiff> list) {
    if (list.isEmpty) {
      return const [
        NewUiFillInDryRunItem(
          marker: NewUiFillInDryRunMarker.skip,
          text: 'Left as is',
        ),
      ];
    }
    return [
      for (final d in list)
        NewUiFillInDryRunItem(
          marker: _markerForDiff(d),
          text: _diffLabel(d),
          detail: (d.note ?? '').trim(),
        ),
    ];
  }

  return [
    NewUiFillInDryRunStep(
      title: 'Sets',
      why: rankBySynergy
          ? 'Planned armor with synergy ranking available.'
          : 'Planned armor from inventory (today\'s Fill In behavior).',
      items: itemsFor(armor),
    ),
    NewUiFillInDryRunStep(
      title: rankBySynergy ? 'Stats that fit the loop' : 'Stats',
      items: const [
        NewUiFillInDryRunItem(
          marker: NewUiFillInDryRunMarker.skip,
          text: 'Left as is',
        ),
      ],
    ),
    NewUiFillInDryRunStep(
      title: 'Weapons',
      items: itemsFor(weapons),
    ),
    NewUiFillInDryRunStep(
      title: 'Aspects, fragments and mods',
      items: itemsFor(other),
    ),
  ];
}

const _weaponWires = {'primary', 'special', 'heavy', 'kinetic', 'energy', 'power'};
const _armorWires = {
  'helmet',
  'arms',
  'chest',
  'legs',
  'class_item',
  'classitem',
};

bool _isWeaponSlot(String slot) {
  final s = slot.trim().toLowerCase();
  return _weaponWires.contains(s);
}

NewUiFillInDryRunMarker _markerForState(String state) {
  switch (state.trim().toLowerCase()) {
    case 'filled':
      return NewUiFillInDryRunMarker.add;
    case 'proposed':
      return NewUiFillInDryRunMarker.change;
    case 'held':
      return NewUiFillInDryRunMarker.keep;
    default:
      return NewUiFillInDryRunMarker.skip;
  }
}

String _rowLabel(FillInSavedSlotRow r) {
  final name = r.itemName.trim().isNotEmpty
      ? r.itemName.trim()
      : r.slotLabel.trim();
  final slot = newUiEquipmentSlotLabelFromWire(r.slotWire);
  return '$slot: $name';
}

NewUiFillInDryRunMarker _markerForDiff(FillInSlotDiff d) {
  final chosen = (d.substituteLabel ?? '').trim();
  final current = d.currentLabel.trim();
  if (d.isHeld && chosen.isEmpty) return NewUiFillInDryRunMarker.keep;
  if (chosen.isEmpty) return NewUiFillInDryRunMarker.skip;
  if (current.isEmpty) return NewUiFillInDryRunMarker.add;
  if (current == chosen) return NewUiFillInDryRunMarker.keep;
  return NewUiFillInDryRunMarker.change;
}

String _diffLabel(FillInSlotDiff d) {
  final slot = newUiEquipmentSlotLabel(d.slot);
  final chosen = (d.substituteLabel ?? '').trim();
  final current = d.currentLabel.trim();
  if (d.isHeld && chosen.isEmpty) {
    return current.isEmpty ? '$slot kept' : '$slot · $current';
  }
  if (chosen.isEmpty) return '$slot left as is';
  if (current.isEmpty) return '$slot · $chosen';
  return '$slot: $current → $chosen';
}

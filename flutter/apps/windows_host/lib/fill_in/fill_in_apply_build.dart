import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../builds_mock/builds_mock_models.dart';
import 'fill_in_labels.dart';

/// Result of applying Fill In diffs to the app build copy (no Bungie writes).
class FillInApplyBuildResult {
  const FillInApplyBuildResult({
    required this.build,
    required this.plan,
    required this.baseline,
  });

  final MockBuild build;
  final FillInSavedBuildPlan plan;

  /// Exact pre-apply snapshot for Undo.
  final MockBuild baseline;
}

/// Apply planned [diffs] onto [build] and build a saved Fill In plan.
///
/// Mirrors Fill In dialog Apply-to-build. Never writes stores — caller
/// persists [plan]. Pins (held + substitute instance ids) are kept.
FillInApplyBuildResult applyFillInDiffsToBuild({
  required MockBuild build,
  required List<FillInSlotDiff> diffs,
  required List<FillInSlotMatch> missing,
}) {
  final baseline = snapshotMockBuildForFillIn(build);

  var next = build;
  final applied = <FillInAppliedSlot>[];
  final slotByWire = <String, MockSlotAssignment>{
    for (final s in next.slots) s.slot: s,
  };

  for (final diff in diffs) {
    final label = diff.applyLabel;
    final original = diff.currentLabel;
    final instanceId = diff.applyInstanceId;
    final itemHash = diff.applyItemHash;
    final filled = diff.isHeld || diff.wouldSubstitute;
    final realLabel = _isRealItemLabel(label);
    final realOriginal = _isRealItemLabel(original);

    if (realLabel ||
        (instanceId != null && instanceId.trim().isNotEmpty)) {
      applied.add(
        FillInAppliedSlot(
          slotWire: diff.slot.wireName,
          label: realLabel ? label.trim() : '',
          originalLabel: realOriginal ? original.trim() : '',
          instanceId: instanceId,
          itemHash: itemHash,
        ),
      );
    }

    if (_isWeaponSlot(diff.slot)) {
      final existingWeapon = slotByWire[diff.slot.wireName];
      final isExotic =
          diff.isExotic || (existingWeapon?.isExoticSlot ?? false);
      if (realLabel &&
          isExotic &&
          (diff.wouldSubstitute || next.exoticWeapon.trim().isEmpty)) {
        next = next.copyWith(
          exoticWeapon: label,
          exoticWeaponSlot: diff.slot.wireName,
        );
      }
      final pieceName = realLabel
          ? label.trim()
          : (existingWeapon?.pieceName ?? '').trim();
      final markFilled = filled && pieceName.isNotEmpty;
      slotByWire[diff.slot.wireName] = MockSlotAssignment(
        slot: diff.slot.wireName,
        setId: existingWeapon?.setId ??
            (isExotic ? 'exotic_weapon' : 'weapon'),
        pieceName: pieceName,
        isExoticSlot: isExotic,
        statTotal: existingWeapon?.statTotal,
        filledIn: markFilled,
      );
      continue;
    }

    if (diff.slot == EquipmentSlot.exoticArmor) {
      if (realLabel) {
        next = next.copyWith(exoticArmor: label);
      }
      continue;
    }

    final existing = slotByWire[diff.slot.wireName];
    final isExotic = diff.isExotic ||
        (existing?.isExoticSlot ?? false) ||
        (realLabel &&
            next.exoticArmor.trim().isNotEmpty &&
            label.trim().toLowerCase() ==
                next.exoticArmor.trim().toLowerCase());
    final pieceName =
        realLabel ? label.trim() : (existing?.pieceName ?? '').trim();
    final markFilled = filled && pieceName.isNotEmpty;
    slotByWire[diff.slot.wireName] = MockSlotAssignment(
      slot: diff.slot.wireName,
      setId: existing?.setId ?? (isExotic ? 'exotic' : 'fill_in'),
      pieceName: pieceName,
      isExoticSlot: isExotic,
      statTotal: existing?.statTotal,
      filledIn: markFilled,
    );

    if (isExotic && realLabel) {
      next = next.copyWith(exoticArmor: label);
    }
  }

  next = next.copyWith(
    slots: List<MockSlotAssignment>.unmodifiable(slotByWire.values),
  );

  final exoticName = next.exoticArmor.trim();
  final missingLabels = [
    for (final slot in missing)
      if (!diffs.any(
        (d) => d.slot == slot.slot && (d.wouldSubstitute || d.isHeld),
      ))
        fillInMissingSlotLabel(
          slot: slot.slot,
          isExotic: diffs.any((d) => d.slot == slot.slot && d.isExotic),
          exoticArmorName: exoticName,
        ),
  ].where((s) => s.trim().isNotEmpty).toList();

  final filledWires = {
    for (final a in applied)
      if (a.label.trim().isNotEmpty) a.slotWire,
  };
  final plan = FillInSavedBuildPlan(
    buildId: next.id,
    missing: missingLabels,
    applied: List<FillInAppliedSlot>.unmodifiable(applied),
    rows: buildFillInSavedSlotRows(
      diffs: diffs,
      exoticArmorName: exoticName,
      filledSlotWires: filledWires,
    ),
    updatedAt: DateTime.now().toUtc().toIso8601String(),
  );

  return FillInApplyBuildResult(
    build: next,
    plan: plan,
    baseline: baseline,
  );
}

/// Deep-ish copy used for Apply/Undo baselines (exact row list restore).
MockBuild snapshotMockBuildForFillIn(MockBuild build) {
  return MockBuild(
    id: build.id,
    name: build.name,
    subclass: build.subclass,
    exoticArmor: build.exoticArmor,
    exoticWeapon: build.exoticWeapon,
    slots: List<MockSlotAssignment>.unmodifiable([
      for (final s in build.slots) s.copyWith(),
    ]),
    loop: build.loop,
    artifact: MockArtifact(
      name: build.artifact.name,
      season: build.artifact.season,
      perks: List<String>.from(build.artifact.perks),
    ),
    setBonuses: [
      for (final b in build.setBonuses)
        MockSetBonus(
          setId: b.setId,
          setName: b.setName,
          pieces: b.pieces,
          tier: b.tier,
          text: b.text,
        ),
    ],
    stats: [
      for (final s in build.stats) MockStatTotal(id: s.id, value: s.value),
    ],
    splitWhy: build.splitWhy,
    creator: build.creator,
    dimLink: build.dimLink,
    exoticWeaponType: build.exoticWeaponType,
    exoticWeaponDamageType: build.exoticWeaponDamageType,
    exoticWeaponSlot: build.exoticWeaponSlot,
    armorSetProposal: build.armorSetProposal,
    setBonusUnresolvedNote: build.setBonusUnresolvedNote,
    isOptimized: build.isOptimized,
  );
}

bool _isWeaponSlot(EquipmentSlot slot) {
  return EquipmentSlot.weaponSlots.contains(slot) ||
      slot == EquipmentSlot.exoticWeapon;
}

bool _isWirePlaceholder(String label) {
  final lower = label.trim().toLowerCase();
  for (final slot in EquipmentSlot.values) {
    if (slot.wireName == lower) return true;
  }
  return false;
}

bool _isRealItemLabel(String label) {
  final trimmed = label.trim();
  if (trimmed.isEmpty) return false;
  if (trimmed == kFillInNoWeaponInDimLink) return false;
  return !_isWirePlaceholder(trimmed);
}

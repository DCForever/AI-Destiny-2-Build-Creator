import 'package:destiny2_storage/destiny2_storage.dart';

import '../../builds_mock/builds_mock_gear_tables.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../../builds_mock/builds_mock_presentation.dart';

/// True when [build.loop] is real gameplay loop text.
///
/// Matrix rows put `name` / `name · creator` into [MockBuild.loop] for card
/// subtitles (DBD-43). That is Source, not a Loop — Overview must not invent
/// loop copy from it.
bool mockBuildHasGameplayLoop(MockBuild build) {
  final loop = build.loop.trim();
  if (loop.isEmpty) return false;
  final name = build.name.trim();
  final creator = (build.creator ?? '').trim();
  if (name.isNotEmpty && loop == name) return false;
  if (name.isNotEmpty &&
      creator.isNotEmpty &&
      loop == '$name · $creator') {
    return false;
  }
  return true;
}

/// Overview Armor rows: always include Class Item.
///
/// Uses shared [buildsMockArmorRows] (DIM enrich already fills class_item when
/// present). When the fifth slot is absent, appends "Not in DIM link".
List<BuildsMockArmorRow> overviewArmorRows({
  required MockBuild build,
  FillInSavedBuildPlan? plan,
  Map<String, List<String>> modsBySlot = const {},
}) {
  final rows = buildsMockArmorRows(
    build: build,
    plan: plan,
    modsBySlot: modsBySlot,
  );
  if (rows.any((r) => r.slotLabel == 'Class Item')) {
    return rows;
  }
  return [
    ...rows,
    const BuildsMockArmorRow(
      slotLabel: 'Class Item',
      itemName: 'Not in DIM link',
      setName: '',
      statTotal: null,
      isExotic: false,
      status: BuildsMockSlotStatus.none,
    ),
  ];
}

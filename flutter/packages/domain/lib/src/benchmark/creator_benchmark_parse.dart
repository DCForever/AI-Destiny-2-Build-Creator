/// Parse checked-in creator_targets.json into benchmark DTOs.
library;

import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_pool.dart';
import 'creator_benchmark_types.dart';

ArmorStatName? _parseStat(String? wire) {
  if (wire == null) return null;
  return ArmorStatName.tryParse(wire);
}

EquipmentSlot? _parseSlot(String? wire) => creatorSlotFromSnapshot(wire);

/// Parse the checked-in `creator_targets.json` document (already loaded).
List<CreatorBenchmarkTarget> parseCreatorBenchmarkTargets(
  Map<String, Object?> doc,
) {
  final rawBuilds = doc['builds'];
  if (rawBuilds is! List) return const [];
  final out = <CreatorBenchmarkTarget>[];
  for (final row in rawBuilds) {
    if (row is! Map) continue;
    final m = Map<String, Object?>.from(row);
    final goals = _parseGoals(m['setGoals']);
    final pieces = _parsePieces(m['legendarySetPieces']);
    final priorities = <ArmorStatName>[];
    final priRaw = m['statPriorities'];
    if (priRaw is List) {
      for (final p in priRaw) {
        final s = _parseStat(p as String?);
        if (s != null) priorities.add(s);
      }
    }
    final counts = <ArmorStatName, int>{};
    final countsRaw = m['statModCounts'];
    if (countsRaw is Map) {
      for (final e in countsRaw.entries) {
        final s = _parseStat(e.key as String?);
        final v = (e.value as num?)?.toInt();
        if (s != null && v != null) counts[s] = v;
      }
    }
    final constraints = <ArmorStatName, int>{};
    final consRaw = m['statConstraints'];
    if (consRaw is List) {
      for (final c in consRaw) {
        if (c is! Map) continue;
        final cm = Map<String, Object?>.from(c);
        final s = _parseStat(cm['stat'] as String?);
        final min = (cm['min'] as num?)?.toInt();
        if (s != null && min != null) constraints[s] = min;
      }
    }
    final arts = <int>[];
    final artsRaw = m['artifactUnlocks'];
    if (artsRaw is List) {
      for (final a in artsRaw) {
        final v = (a as num?)?.toInt();
        if (v != null) arts.add(v);
      }
    }
    out.add(
      CreatorBenchmarkTarget(
        dimId: (m['dimId'] as String?)?.trim() ?? '',
        name: (m['name'] as String?)?.trim() ?? '',
        season: (m['season'] as String?)?.trim() ?? '',
        path: m['path'] as String?,
        exoticArmorHash: (m['exoticArmorHash'] as num?)?.toInt(),
        exoticArmorName: m['exoticArmorName'] as String?,
        exoticSlot: _parseSlot(m['exoticSlot'] as String?),
        setGoals: goals,
        legendarySetPieces: pieces,
        statPriorities: priorities,
        statModCounts: counts,
        statConstraints: constraints,
        artifactUnlocks: arts,
      ),
    );
  }
  return out;
}

List<SetBonusCoverageGoal> _parseGoals(Object? raw) {
  if (raw is! List) return const [];
  final goals = <SetBonusCoverageGoal>[];
  for (final g in raw) {
    if (g is! Map) continue;
    final gm = Map<String, Object?>.from(g);
    final key = (gm['setBonusKey'] as String?)?.trim() ?? '';
    final min = (gm['minPieces'] as num?)?.toInt();
    if (key.isEmpty || min == null) continue;
    goals.add(SetBonusCoverageGoal(setBonusKey: key, minPieces: min));
  }
  return goals;
}

List<CreatorLegendaryPiece> _parsePieces(Object? raw) {
  if (raw is! List) return const [];
  final pieces = <CreatorLegendaryPiece>[];
  for (final p in raw) {
    if (p is! Map) continue;
    final pm = Map<String, Object?>.from(p);
    final slot = _parseSlot(pm['slot'] as String?);
    final hash = (pm['hash'] as num?)?.toInt();
    final key = (pm['setBonusKey'] as String?)?.trim() ?? '';
    if (slot == null || hash == null || key.isEmpty) continue;
    pieces.add(
      CreatorLegendaryPiece(hash: hash, slot: slot, setBonusKey: key),
    );
  }
  return pieces;
}

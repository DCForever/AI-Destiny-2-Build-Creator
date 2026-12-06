/// Hold-out weapon recommendation benchmark (DBD-43).
///
/// For each peer row with known Uses weapons: exclude self, recommend from
/// owned inventory under OFF (element/verb only) vs ON (peers + element/verb),
/// measure share of creator non-exotic Uses names that appear in top-3.
library;

import '../fill_in/fill_in_inventory.dart';
import '../fill_in/recommend_weapons_from_spec.dart';
import '../models/equipment.dart';
import 'creator_benchmark_partial_spec.dart' show keywordFromCreatorName;

/// Aggregate off vs on for weapon top-3 hit rate.
class WeaponRecommendOffVsOn {
  const WeaponRecommendOffVsOn({
    required this.total,
    required this.scored,
    required this.offTop3HitRate,
    required this.onTop3HitRate,
    required this.deltaTop3HitRate,
    required this.oracleNameCount,
  });

  final int total;
  final int scored;
  final double offTop3HitRate;
  final double onTop3HitRate;
  final double deltaTop3HitRate;
  final int oracleNameCount;

  Map<String, Object?> toJson() => {
        'total': total,
        'scored': scored,
        'offTop3HitRate': offTop3HitRate,
        'onTop3HitRate': onTop3HitRate,
        'deltaTop3HitRate': deltaTop3HitRate,
        'oracleNameCount': oracleNameCount,
      };
}

double _hitRate({
  required List<String> oracleNames,
  required WeaponRecommendResult rec,
}) {
  if (oracleNames.isEmpty) return 0.0;
  final recommended = <String>{
    for (final slot in rec.bySlot)
      for (final p in slot.picks)
        if (p.item.name != null) p.item.name!.trim().toLowerCase(),
  };
  var hits = 0;
  for (final n in oracleNames) {
    if (recommended.contains(n.trim().toLowerCase())) hits += 1;
  }
  return hits / oracleNames.length;
}

/// Hold-out benchmark. [inventory] should be owned weapons only.
WeaponRecommendOffVsOn runWeaponRecommendHoldOut({
  required List<WeaponPeerCorpusEntry> corpus,
  required List<FillInInventoryItem> inventory,
  int maxPerSlot = 3,
}) {
  var scored = 0;
  var offHits = 0.0;
  var onHits = 0.0;
  var oracleNames = 0;

  for (final target in corpus) {
    final uses = [
      for (final n in target.usesWeaponNames)
        if (n.trim().isNotEmpty) n.trim(),
    ];
    // Oracle = Uses names that exist as non-exotic owned inventory.
    final ownedOracle = <String>[];
    for (final name in uses) {
      final key = name.toLowerCase();
      final match = inventory.any(
        (i) =>
            !i.isExotic &&
            (i.name ?? '').trim().toLowerCase() == key &&
            _isCombat(i.slot),
      );
      if (match) ownedOracle.add(name);
    }
    if (ownedOracle.isEmpty) continue;

    final keyword = keywordFromCreatorName(target.name ?? target.id);
    final emptySlots = EquipmentSlot.weaponSlots.toList();

    final off = recommendWeaponsFromSpec(
      exoticName: target.exoticName,
      subclassKey: target.subclassKey,
      keyword: keyword,
      emptySlots: emptySlots,
      inventory: inventory,
      corpus: const [], // OFF: no peer corpus
      excludeIds: {target.id},
      maxPerSlot: maxPerSlot,
    );
    final on = recommendWeaponsFromSpec(
      exoticName: target.exoticName,
      subclassKey: target.subclassKey,
      keyword: keyword,
      emptySlots: emptySlots,
      inventory: inventory,
      corpus: corpus,
      excludeIds: {target.id},
      maxPerSlot: maxPerSlot,
    );

    final offRate = _hitRate(oracleNames: ownedOracle, rec: off);
    final onRate = _hitRate(oracleNames: ownedOracle, rec: on);
    scored += 1;
    offHits += offRate;
    onHits += onRate;
    oracleNames += ownedOracle.length;
  }

  final offRate = scored == 0 ? 0.0 : offHits / scored;
  final onRate = scored == 0 ? 0.0 : onHits / scored;
  return WeaponRecommendOffVsOn(
    total: corpus.length,
    scored: scored,
    offTop3HitRate: offRate,
    onTop3HitRate: onRate,
    deltaTop3HitRate: onRate - offRate,
    oracleNameCount: oracleNames,
  );
}

bool _isCombat(EquipmentSlot slot) =>
    slot == EquipmentSlot.primary ||
    slot == EquipmentSlot.special ||
    slot == EquipmentSlot.heavy;

String weaponRecommendOffVsOnMarkdown(WeaponRecommendOffVsOn cmp) {
  final buf = StringBuffer();
  buf.writeln('# Weapon recommend — partial-spec hold-out (top-3)');
  buf.writeln();
  buf.writeln('| Metric | Off | On | Delta |');
  buf.writeln('| --- | ---: | ---: | ---: |');
  buf.writeln(
    '| Top-3 hit rate (owned Uses names) | ${_pct(cmp.offTop3HitRate)} | '
    '${_pct(cmp.onTop3HitRate)} | ${_pctDelta(cmp.deltaTop3HitRate)} |',
  );
  buf.writeln();
  buf.writeln('- Scored builds: ${cmp.scored} / ${cmp.total}');
  buf.writeln('- Oracle owned Uses names: ${cmp.oracleNameCount}');
  return buf.toString();
}

String _pct(double v) => '${(v * 100).toStringAsFixed(2)}%';
String _pctDelta(double v) {
  final sign = v > 0 ? '+' : '';
  return '$sign${(v * 100).toStringAsFixed(2)} pp';
}

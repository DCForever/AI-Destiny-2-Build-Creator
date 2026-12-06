import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:drift/drift.dart' show Value;
import 'package:test/test.dart';

/// Synthetic fixture catalog for apply result-count asserts (DBD-41).
const _fixtureCatalog = <CatalogItem>[
  CatalogItem(
    hash: 1,
    name: 'Edge Transit',
    slot: 'Energy',
    element: 'Void',
    ammo: 'Special',
    itemTypeName: 'Grenade Launcher',
    isExotic: false,
  ),
  CatalogItem(
    hash: 2,
    name: "Dragon's Breath",
    slot: 'Power',
    element: 'Solar',
    ammo: 'Heavy',
    itemTypeName: 'Rocket Launcher',
    isExotic: true,
  ),
  CatalogItem(
    hash: 3,
    name: 'Arc Logic',
    slot: 'Energy',
    element: 'Arc',
    ammo: 'Primary',
    itemTypeName: 'Auto Rifle',
    isExotic: false,
  ),
  CatalogItem(
    hash: 4,
    name: 'Void Buddy',
    slot: 'Kinetic',
    element: 'Void',
    ammo: 'Primary',
    itemTypeName: 'Hand Cannon',
    isExotic: false,
  ),
];

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> seedUser() => insertUser(
        db,
        bungieMembershipId: 'm-dbd41-filters',
        membershipType: 3,
        displayName: 'FilterSkeptic',
      );

  group('DBD-41 skeptic: saved filter collections', () {
    test('save → reload round-trip; apply sets exact filters + result counts',
        () async {
      final userId = await seedUser();
      final created = await createCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        name: 'Void kinetic',
        browseMode: kCatalogBrowseModeWeapons,
        scope: kCatalogScopeAll,
        elements: const CatalogFacetSelection(include: ['Void']),
        slots: const CatalogFacetSelection(include: ['Kinetic']),
        sortKeys: const ['slot', 'name'],
        groupBy: const ['element'],
        id: 'fc-void-kinetic',
        nowIso: '2026-12-05T00:00:00.000Z',
      );

      final reloaded = await getCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        id: 'fc-void-kinetic',
      );
      expect(reloaded, isNotNull);
      expect(reloaded!.id, created.id);
      expect(reloaded.name, 'Void kinetic');
      expect(reloaded.elements.include, ['Void']);
      expect(reloaded.slots.include, ['Kinetic']);
      expect(reloaded.sortKeys, ['slot', 'name']);
      expect(reloaded.groupBy, ['element']);
      // Negative: Solar was never saved.
      expect(reloaded.elements.include, isNot(contains('Solar')));

      final client = await applyCatalogFilterCollectionAsClientFilters(
        db,
        userId: userId,
        id: 'fc-void-kinetic',
      );
      expect(client, isNotNull);
      expect(normalizeFacet(client!.elements).include, ['Void']);
      expect(normalizeFacet(client.slots).include, ['Kinetic']);

      final matches = filterCatalogClient(_fixtureCatalog, client);
      expect(
        matches.map((i) => i.hash).toList(),
        [4],
        reason: 'Void + Kinetic must match only fixture hash 4',
      );
      expect(matches, hasLength(1));
      // Negative: other fixtures must not survive the applied filters.
      expect(matches.map((i) => i.hash), isNot(contains(1)));
      expect(matches.map((i) => i.hash), isNot(contains(2)));
      expect(matches.map((i) => i.hash), isNot(contains(3)));
    });

    test('rename and remove change only the targeted preset', () async {
      final userId = await seedUser();
      await createCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        name: 'Keep Me',
        browseMode: kCatalogBrowseModeWeapons,
        query: 'keep-query',
        id: 'keep',
        nowIso: '2026-12-05T00:00:00.000Z',
      );
      await createCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        name: 'Change Me',
        browseMode: kCatalogBrowseModeWeapons,
        query: 'change-query',
        id: 'change',
        nowIso: '2026-12-05T00:00:00.000Z',
      );

      final renamed = await renameCatalogFilterCollection(
        db,
        userId: userId,
        id: 'change',
        name: 'Changed',
        nowIso: '2026-12-05T01:00:00.000Z',
      );
      expect(renamed!.name, 'Changed');
      expect(renamed.query, 'change-query');

      final keepAfterRename = await getCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        id: 'keep',
      );
      expect(keepAfterRename!.name, 'Keep Me');
      expect(keepAfterRename.query, 'keep-query');
      // Negative: rename must not rewrite the sibling.
      expect(keepAfterRename.name, isNot('Changed'));
      expect(keepAfterRename.query, isNot('change-query'));

      expect(
        await deleteCatalogFilterCollectionUseCase(
          db,
          userId: userId,
          id: 'change',
        ),
        isTrue,
      );
      expect(
        await getCatalogFilterCollectionUseCase(
          db,
          userId: userId,
          id: 'change',
        ),
        isNull,
      );

      final keepAfterDelete = await getCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        id: 'keep',
      );
      expect(keepAfterDelete, isNotNull);
      expect(keepAfterDelete!.name, 'Keep Me');
      expect(keepAfterDelete.query, 'keep-query');
      // Negative: delete must not remove the sibling.
      final listed = await listCatalogFilterCollectionsUseCase(
        db,
        userId: userId,
        browseMode: kCatalogBrowseModeWeapons,
      );
      expect(listed.map((c) => c.id), ['keep']);
      expect(listed.map((c) => c.id), isNot(contains('change')));
    });

    test('corrupt filters_json loads empty criteria and is not rewritten',
        () async {
      final userId = await seedUser();
      const corruptPayload = 'NOT_JSON{{{';
      await db.into(db.catalogFilterCollections).insert(
            CatalogFilterCollectionsCompanion.insert(
              id: 'corrupt-row',
              userId: userId,
              browseMode: 'weapons',
              name: 'Broken',
              filtersJson: const Value(corruptPayload),
              createdAt: '2026-12-05T00:00:00.000Z',
              updatedAt: '2026-12-05T00:00:00.000Z',
            ),
          );

      final loaded = await getCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        id: 'corrupt-row',
      );
      expect(loaded, isNotNull);
      expect(loaded!.name, 'Broken');
      expect(loaded.scope, kCatalogScopeAll);
      expect(loaded.query, isNull);
      expect(loaded.exotic, isNull);
      expect(loaded.elements.isEmpty, isTrue);
      expect(loaded.ammos.isEmpty, isTrue);
      expect(loaded.slots.isEmpty, isTrue);
      // Negative: must not invent filter criteria from corrupt JSON.
      expect(loaded.elements.include, isEmpty);
      expect(loaded.query, isNot('adept'));

      final raw = await (db.select(db.catalogFilterCollections)
            ..where((t) => t.id.equals('corrupt-row')))
          .getSingle();
      expect(
        raw.filtersJson,
        corruptPayload,
        reason: 'load must not rewrite corrupt filters_json until user saves',
      );
    });

    test('soft apply never invokes equip/move/Bungie write surface', () async {
      final userId = await seedUser();
      await createCatalogFilterCollectionUseCase(
        db,
        userId: userId,
        name: 'Soft only',
        browseMode: kCatalogBrowseModeWeapons,
        elements: const CatalogFacetSelection(include: ['Solar']),
        id: 'soft',
        nowIso: '2026-12-05T00:00:00.000Z',
      );

      final applied = await applyCatalogFilterCollection(
        db,
        userId: userId,
        id: 'soft',
      );
      expect(applied!.elements.include, ['Solar']);

      // Soft apply is a pure load — inventory rows stay empty (negative).
      final inventory = await (db.select(db.inventoryItems)).get();
      expect(inventory, isEmpty);
      final client = catalogClientFiltersFromCollection(applied);
      final matches = filterCatalogClient(_fixtureCatalog, client);
      expect(matches.map((i) => i.hash).toList(), [2]);
      // Negative: Soft apply must not invent inventory or touch other modes.
      final armorListed = await listCatalogFilterCollectionsUseCase(
        db,
        userId: userId,
        browseMode: kCatalogBrowseModeArmor,
      );
      expect(armorListed, isEmpty);
    });
  });
}

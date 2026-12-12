import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:test/test.dart';

class _CountingCache implements EntityCacheReader {
  _CountingCache({this.populated = true, this.throwDecodeError = false});

  bool populated;
  bool throwDecodeError;
  int storeLoads = 0;
  Completer<void>? gate;

  @override
  String get version => 'counted-v1';

  @override
  Future<EntityCacheMeta?> getMeta() async => null;

  @override
  Future<List<T>> getStore<T>(MvpStoreName name) async {
    storeLoads++;
    final activeGate = gate;
    if (activeGate != null && !activeGate.isCompleted) {
      await activeGate.future;
    } else {
      await Future<void>.delayed(Duration.zero);
    }
    if (throwDecodeError && name == MvpStoreName.weapons) {
      throw const FormatException('corrupt store json');
    }
    if (populated && name == MvpStoreName.exoticArmor) {
      return <ExoticArmorRecord>[
        const ExoticArmorRecord(
          hash: 200,
          name: 'Synthoceps',
          searchName: 'synthoceps',
          classType: DestinyClassName.titan,
          slot: ArmorSlotName.gauntlets,
          intrinsic: NamedDescription(
            name: 'Biotic Enhancements',
            description: 'Improved melee.',
          ),
        ),
      ].cast<T>();
    }
    return <T>[];
  }
}

void main() {
  late Directory tmp;
  late StorageRoot root;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('dart-020-catalog-');
    root = StorageRoot(basePath: tmp.path);
    await root.ensureLayout();
  });

  tearDown(() async {
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
  });

  Future<void> writeEntityFixtures(String version) async {
    await File(root.currentVersionPath).writeAsString(
      jsonEncode({'version': version}),
    );
    final weapons = [
      {
        'hash': 100,
        'name': 'Void GL',
        'searchName': 'void gl',
        'icon': null,
        'slot': 'Energy',
        'element': 'Void',
        'ammo': 'Special',
        'frame': 'Adaptive Frame',
        'itemTypeName': 'Grenade Launcher',
        'originTraitHashes': <int>[],
        'perkColumns': <Map<String, dynamic>>[],
      },
      {
        'hash': 101,
        'name': 'Solar Rocket',
        'searchName': 'solar rocket',
        'icon': null,
        'slot': 'Power',
        'element': 'Solar',
        'ammo': 'Heavy',
        'frame': 'Adaptive Frame',
        'itemTypeName': 'Rocket Launcher',
        'originTraitHashes': <int>[],
        'perkColumns': <Map<String, dynamic>>[],
      },
    ];
    final armor = [
      {
        'hash': 200,
        'name': 'Synthoceps',
        'searchName': 'synthoceps',
        'icon': null,
        'classType': 'Titan',
        'slot': 'Gauntlets',
        'intrinsic': {
          'name': 'Biotic Enhancements',
          'description': 'Improved melee.',
        },
        'archetype': 'Brawler',
        'flavorText': '',
      },
    ];
    await File(root.entityStorePath(version, 'weapons'))
        .parent
        .create(recursive: true);
    await File(root.entityStorePath(version, 'weapons'))
        .writeAsString(jsonEncode(weapons));
    await File(root.entityStorePath(version, 'exotic-armor'))
        .writeAsString(jsonEncode(armor));
    await File(root.entityCacheMetaPath(version)).writeAsString(
      jsonEncode({
        'manifestVersion': version,
        'builtAt': '2026-07-24T00:00:00.000Z',
        'counts': {'weapons': 2, 'exotic-armor': 1},
      }),
    );
  }

  group('OfflineCatalog', () {
    test('no version → empty with noVersion reason', () async {
      final catalog = OfflineCatalog(storageRoot: root);
      final result = await catalog.loadBase();
      expect(result.ok, isTrue);
      expect(result.items, isEmpty);
      expect(result.emptyReason, CatalogEmptyReason.noVersion);
      expect(catalog.browse(), isEmpty);
    });

    test('loads fixture entities and filters without inventory', () async {
      const version = 'offline-cat-1';
      await writeEntityFixtures(version);

      final catalog = OfflineCatalog(storageRoot: root);
      final result = await catalog.loadBase();
      expect(result.ok, isTrue);
      expect(result.version, version);
      expect(result.items, hasLength(3));
      expect(result.items.every((i) => i.owned == false), isTrue);
      expect(result.items.every((i) => i.ownedCount == 0), isTrue);

      final solar = catalog.browse(
        const CatalogClientFilters(
          elements: FacetFilter(include: ['Solar']),
        ),
      );
      expect(solar.map((i) => i.hash), [101]);

      final exotic = catalog.browse(
        const CatalogClientFilters(exotic: true),
      );
      expect(exotic.map((i) => i.hash), [200]);
      expect(exotic.single.isExotic, isTrue);

      final text = catalog.browse(
        const CatalogClientFilters(query: 'void'),
      );
      expect(text.map((i) => i.hash), [100]);
    });

    test('explicit version override without current-version file', () async {
      const version = 'fixed-ver';
      await writeEntityFixtures(version);
      // Remove current-version so only explicit version works
      final cv = File(root.currentVersionPath);
      if (await cv.exists()) await cv.delete();

      final catalog = OfflineCatalog(storageRoot: root, version: version);
      final result = await catalog.loadBase();
      expect(result.items, hasLength(3));
    });

    test('missing stores for version → empty noStores', () async {
      await File(root.currentVersionPath).writeAsString(
        jsonEncode({'version': 'ghost'}),
      );
      final catalog = OfflineCatalog(storageRoot: root);
      final result = await catalog.loadBase();
      expect(result.ok, isTrue);
      expect(result.items, isEmpty);
      expect(result.emptyReason, CatalogEmptyReason.noStores);
    });

    test('deduplicates concurrent and same-version loads', () async {
      final cache = _CountingCache();
      final catalog = OfflineCatalog(cache: cache);

      final first = catalog.loadBase();
      final concurrent = catalog.loadBase();
      expect(identical(first, concurrent), isTrue);
      await Future.wait([first, concurrent]);
      final counts = <int>[cache.storeLoads];

      await catalog.loadBase();
      counts.add(cache.storeLoads);

      await catalog.loadBase(force: true);
      counts.add(cache.storeLoads);
      expect(counts, [8, 8, 16]);
    });

    test('retries empty noStores loads and honors force during in-flight load',
        () async {
      final cache = _CountingCache(populated: false);
      final catalog = OfflineCatalog(cache: cache);

      final empty = await catalog.loadBase();
      expect(empty.emptyReason, CatalogEmptyReason.noStores);

      // Same version now has stores; non-forced load retries instead of
      // returning the stale empty result.
      cache.populated = true;
      final gate = Completer<void>();
      cache.gate = gate;
      final inFlight = catalog.loadBase();
      final forced = catalog.loadBase(force: true);
      expect(identical(inFlight, forced), isFalse);
      gate.complete();
      final results = await Future.wait([inFlight, forced]);
      expect(results.last.items, hasLength(1));
      expect(cache.storeLoads, 24);
    });

    test('surfaces corrupt store decode errors on native and injected caches',
        () async {
      const version = 'corrupt-v1';
      await writeEntityFixtures(version);
      await File(root.entityStorePath(version, 'mods'))
          .writeAsString('{broken');

      final nativeResult = await OfflineCatalog(storageRoot: root).loadBase();
      final injectedResult = await OfflineCatalog(
        cache: _CountingCache(throwDecodeError: true),
      ).loadBase();
      expect(
        [nativeResult.ok, injectedResult.ok],
        [false, false],
      );
      expect(nativeResult.error, contains('FormatException'));
      expect(injectedResult.error, contains('corrupt store json'));
    });
  });
}

/// Standing Apply replay for Daniel's Nov 23, 2026 Warlock Apply failure
/// classes (PRs 69–74).
///
/// Read-only / mocked only: uses [planApplySockets] + [applyToCharacter] with
/// [createMockWriteClient]. No Bungie network, OAuth, or live writes.
///
/// Hash notes
/// - Real / real-shaped from existing fixtures: Voidwalker `2849050827`,
///   Empty Mod Socket `481675395`, Legs bucket `20886954`, Helmet
///   `3448274439`, Arms `3551918588`, tuning category hash `1510949672`.
/// - Obviously fake (9xxxxxxx): Nova Warp, Empowering Rift, Chaos Accelerant,
///   Feed the Void, Echo of Harvest/Undermining, Cruelty Song, Electro-Brass,
///   Lustrous Boots item, Stay Frosty, armor/mod filler hashes.
library;

import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:test/test.dart';

void main() {
  const ctx = WriteClientContext(accessToken: 'test-token', membershipType: 3);
  const target = 'char-warlock';

  // Real / real-shaped fixtures.
  const voidwalkerHash = 2849050827;
  const emptyModSocket = 481675395;
  const helmetBucket = 3448274439;
  const armsBucket = 3551918588;
  const legsBucket = 20886954;
  const chestBucket = 14239492;
  const subclassBucket = kSubclassBucketHash;
  const tuningHash = 1510949672;

  // Obviously fake hashes (not in live manifest fixtures).
  const novaWarp = 9000000011;
  const empoweringRift = 9000000012;
  const chaosAccelerant = 9000000021;
  const feedTheVoid = 9000000022;
  const echoHarvest = 9000000031;
  const echoUndermining = 9000000032;
  const crueltySong = 9000000901;
  const electroBrass = 9000000902;
  const lustrousBootsHash = 9000007701;
  const stayFrostyHash = 9000009005;
  const exoticWeaponHash = 9000009004;
  const innervation = 9000002101;
  const overBudgetMod = 9000002199;
  const helmetArmorHash = 9000002800;
  const armsArmorHash = 9000002801;
  const legsArmorHash = 9000002803;

  group('Nov 23 Warlock Apply replay (PRs 69-74)', () {
    test(
      '1. vault/full bucket: free slot then equip; locked bucket honest message',
      () async {
        final transfers = <TransferItemArgs>[];
        final client = createMockWriteClient(
          transferItem: (c, a) async => transfers.add(a),
          equipItems: (c, a) async => [
                for (final id in a.itemIds)
                  EquipItemResultEntry(
                    instanceId: id,
                    equipStatus: kPlatformErrorSuccess,
                  ),
              ],
        );

        // Lustrous Boots in vault (equipment bucket already resolved).
        // Character Legs full with one unlocked filler → eviction then equip.
        final freeableInventory = <ApplyInventoryItem>[
          const ApplyInventoryItem(
            instanceId: 'vault-lustrous',
            itemHash: lustrousBootsHash,
            location: 'vault',
            bucketHash: legsBucket,
            name: 'Lustrous Boots',
            isExotic: true,
          ),
          const ApplyInventoryItem(
            instanceId: 'eq-legs',
            itemHash: 10,
            location: 'equipped',
            bucketHash: legsBucket,
            characterId: target,
            power: 200,
            name: 'Equipped Legs',
          ),
          for (var i = 0; i < 9; i++)
            ApplyInventoryItem(
              instanceId: 'fill-legs-$i',
              itemHash: 50 + i,
              location: 'character',
              bucketHash: legsBucket,
              characterId: target,
              power: i,
              name: 'Filler Legs $i',
              isLocked: false,
            ),
        ];

        final freeable = await applyToCharacter(
          writeClient: client,
          ctx: ctx,
          characterId: target,
          items: const [
            ApplyToCharacterItem(
              id: 'legs',
              label: 'Lustrous Boots',
              itemHash: lustrousBootsHash,
              instanceId: 'vault-lustrous',
              slot: 'legs',
              isExotic: true,
            ),
          ],
          inventory: freeableInventory,
        );

        expect(
          transfers.where((t) => t.transferToVault).map((t) => t.instanceId),
          contains('fill-legs-0'),
        );
        expect(
          transfers.any(
            (t) => t.instanceId == 'vault-lustrous' && !t.transferToVault,
          ),
          isTrue,
        );
        expect(freeable.appliedCount, 1);
        expect(
          freeable.items.any(
            (r) =>
                r.id.startsWith(kApplyMakeRoomRowIdPrefix) &&
                r.label == kMakeRoomMovedToVaultMessage('Filler Legs 0'),
          ),
          isTrue,
        );

        // Alternate inventory: every candidate locked → honest refuse, 0 moves.
        var lockedTransfers = 0;
        final lockedClient = createMockWriteClient(
          transferItem: (c, a) async => lockedTransfers += 1,
          equipItems: (c, a) async => const [],
        );
        final lockedInventory = <ApplyInventoryItem>[
          const ApplyInventoryItem(
            instanceId: 'vault-exotic-w',
            itemHash: exoticWeaponHash,
            location: 'vault',
            bucketHash: 1498876634,
            name: 'Exotic weapon',
            isExotic: true,
          ),
          const ApplyInventoryItem(
            instanceId: 'eq-w',
            itemHash: 10,
            location: 'equipped',
            bucketHash: 1498876634,
            characterId: target,
          ),
          for (var i = 0; i < 9; i++)
            ApplyInventoryItem(
              instanceId: 'locked-w-$i',
              itemHash: 100 + i,
              location: 'character',
              bucketHash: 1498876634,
              characterId: target,
              isLocked: true,
            ),
        ];

        final locked = await applyToCharacter(
          writeClient: lockedClient,
          ctx: ctx,
          characterId: target,
          items: const [
            ApplyToCharacterItem(
              id: 'exotic-weapon',
              label: 'Exotic weapon',
              itemHash: exoticWeaponHash,
              instanceId: 'vault-exotic-w',
              slot: 'exotic_weapon',
              isExotic: true,
            ),
          ],
          inventory: lockedInventory,
        );

        expect(lockedTransfers, 0);
        expect(
          locked.items.single.reason,
          kCharacterSlotFullNoUnlockedItemMessage,
        );
        expect(
          locked.items.single.reason,
          isNot(contains('tried to free a slot')),
        );
      },
    );

    test(
      '2–7. Voidwalker plan: plugs, fragments, energy, tuning, cosmetics, already-set',
      () async {
        final subclassAllowed = buildApplyAllowedPlugHashesBySocket(
          manifestPlugSetBySocket: const {
            0: {novaWarp},
            1: {empoweringRift},
            5: {chaosAccelerant, feedTheVoid},
            6: {chaosAccelerant, feedTheVoid},
            7: {echoHarvest, echoUndermining},
            8: {echoHarvest, echoUndermining},
            9: {echoHarvest, echoUndermining},
          },
          liveReusableBySocket: const {},
          equippedBySocket: const {
            0: novaWarp, // already set → no write
            1: 99,
            5: 20,
            6: 20,
          },
          unlockedPlugHashes: const {
            novaWarp,
            empoweringRift,
            chaosAccelerant,
            feedTheVoid,
            echoHarvest,
            echoUndermining,
          },
        );

        final helmetAllowed = buildApplyAllowedPlugHashesBySocket(
          manifestPlugSetBySocket: {
            0: {innervation, emptyModSocket},
            4: {crueltySong},
            11: {tuningHash},
          },
          liveReusableBySocket: const {},
          equippedBySocket: const {0: emptyModSocket, 4: crueltySong},
          unlockedPlugHashes: {innervation, emptyModSocket, crueltySong, tuningHash},
        );

        final armsAllowedUnlocked = buildApplyAllowedPlugHashesBySocket(
          manifestPlugSetBySocket: const {
            10: {electroBrass},
          },
          liveReusableBySocket: const {},
          equippedBySocket: const {},
          unlockedPlugHashes: const {electroBrass},
        );

        final legsAllowedOver = buildApplyAllowedPlugHashesBySocket(
          manifestPlugSetBySocket: {
            0: {overBudgetMod, emptyModSocket},
          },
          liveReusableBySocket: const {},
          equippedBySocket: const {0: emptyModSocket},
          unlockedPlugHashes: {overBudgetMod, emptyModSocket},
        );

        ApplyManifestPlugDef? plugDef(int h) {
          switch (h) {
            case novaWarp:
              return const ApplyManifestPlugDef(
                hash: novaWarp,
                name: 'Nova Warp',
                plugCategoryIdentifier: 'warlock.void.supers',
              );
            case empoweringRift:
              return const ApplyManifestPlugDef(
                hash: empoweringRift,
                name: 'Empowering Rift',
                plugCategoryIdentifier: 'warlock.void.class_abilities',
              );
            case chaosAccelerant:
              return const ApplyManifestPlugDef(
                hash: chaosAccelerant,
                name: 'Chaos Accelerant',
                plugCategoryIdentifier: 'warlock.void.aspects',
                fragmentCapacity: 1,
              );
            case feedTheVoid:
              return const ApplyManifestPlugDef(
                hash: feedTheVoid,
                name: 'Feed the Void',
                plugCategoryIdentifier: 'warlock.void.aspects',
                fragmentCapacity: 1,
              );
            case echoHarvest:
              return const ApplyManifestPlugDef(
                hash: echoHarvest,
                name: 'Echo of Harvest',
                plugCategoryIdentifier: 'shared.void.fragments',
              );
            case echoUndermining:
              return const ApplyManifestPlugDef(
                hash: echoUndermining,
                name: 'Echo of Undermining',
                plugCategoryIdentifier: 'shared.void.fragments',
              );
            case emptyModSocket:
              return const ApplyManifestPlugDef(
                hash: emptyModSocket,
                name: 'Empty Mod Socket',
                plugCategoryIdentifier: 'enhancements.multiperk',
              );
            case innervation:
              return const ApplyManifestPlugDef(
                hash: innervation,
                name: 'Innervation',
                plugCategoryIdentifier: 'enhancements.v2_head',
                energyCost: 1,
              );
            case overBudgetMod:
              return const ApplyManifestPlugDef(
                hash: overBudgetMod,
                name: 'Expensive Legs Mod',
                plugCategoryIdentifier: 'enhancements.v2_legs',
                energyCost: 9,
              );
            case tuningHash:
              return const ApplyManifestPlugDef(
                hash: tuningHash,
                name: '+Class / -Melee',
                plugCategoryIdentifier:
                    'core.gear_systems.armor_tiering.plugs.tuning.mods',
              );
            case crueltySong:
              return const ApplyManifestPlugDef(
                hash: crueltySong,
                name: 'Cruelty Song',
                plugCategoryIdentifier: 'shader',
              );
            case electroBrass:
              return const ApplyManifestPlugDef(
                hash: electroBrass,
                name: 'Electro-Brass',
                plugCategoryIdentifier: 'armor_skins_warlock_arms',
              );
            default:
              return null;
          }
        }

        final manifest = ApplySocketManifestLookup(
          itemDef: (h) {
            if (h == voidwalkerHash) {
              return ApplyManifestItemDef(
                hash: voidwalkerHash,
                name: 'Voidwalker',
                socketCategories: const [
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 457473665,
                    socketIndexes: [0],
                  ),
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 309722977,
                    socketIndexes: [1, 2, 3, 4],
                  ),
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 2047681910,
                    socketIndexes: [5, 6],
                  ),
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 271461480,
                    socketIndexes: [7, 8, 9],
                  ),
                ],
                socketPlugCategoryHint: const {
                  0: 'warlock.void.supers',
                  1: 'warlock.void.class_abilities',
                  2: 'warlock.void.movement',
                  3: 'warlock.void.melee',
                  4: 'warlock.void.grenades',
                  5: 'warlock.void.aspects',
                  6: 'warlock.void.aspects',
                  7: 'shared.void.fragments',
                  8: 'shared.void.fragments',
                  9: 'shared.void.fragments',
                },
                allowedPlugHashesBySocket: subclassAllowed,
              );
            }
            if (h == helmetArmorHash) {
              return ApplyManifestItemDef(
                hash: helmetArmorHash,
                name: 'Helmet',
                socketCategories: const [
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 590099826,
                    socketIndexes: [0],
                  ),
                ],
                socketPlugCategoryHint: const {
                  0: 'enhancements.v2_head',
                  4: 'shader',
                  11: 'core.gear_systems.armor_tiering.plugs.tuning.mods',
                },
                allowedPlugHashesBySocket: helmetAllowed,
                emptyPlugHashBySocket: const {0: emptyModSocket},
              );
            }
            if (h == armsArmorHash) {
              return ApplyManifestItemDef(
                hash: armsArmorHash,
                name: 'Briarbinds',
                socketPlugCategoryHint: const {
                  10: 'armor_skins_warlock_arms',
                },
                allowedPlugHashesBySocket: armsAllowedUnlocked,
              );
            }
            if (h == legsArmorHash) {
              return ApplyManifestItemDef(
                hash: legsArmorHash,
                name: 'Lustrous Boots',
                socketCategories: const [
                  ApplyManifestSocketCategory(
                    socketCategoryHash: 590099826,
                    socketIndexes: [0],
                  ),
                ],
                socketPlugCategoryHint: const {
                  0: 'enhancements.v2_legs',
                },
                allowedPlugHashesBySocket: legsAllowedOver,
                emptyPlugHashBySocket: const {0: emptyModSocket},
              );
            }
            return null;
          },
          plugDef: plugDef,
          resolveUniquePlugHashByName: (n) {
            switch (n.trim()) {
              case 'Nova Warp':
                return novaWarp;
              case 'Empowering Rift':
                return empoweringRift;
              case 'Chaos Accelerant':
                return chaosAccelerant;
              case 'Feed the Void':
                return feedTheVoid;
              case 'Echo of Harvest':
                return echoHarvest;
              case 'Echo of Undermining':
                return echoUndermining;
              case 'Innervation':
                return innervation;
              case '+Class / -Melee':
                return tuningHash;
              case 'Cruelty Song':
                return crueltySong;
              case 'Electro-Brass':
                return electroBrass;
              case 'Expensive Legs Mod':
                return overBudgetMod;
              default:
                return null;
            }
          },
        );

        // DIM-style duplicate shader rows in the build.
        final plan = planApplySockets(
          characterId: target,
          build: const ApplyBuildSocketInputs(
            subclassHash: voidwalkerHash,
            subclassName: 'Voidwalker',
            subclassPlugs: [
              ApplyNamedPlug(name: 'Nova Warp', hash: novaWarp),
              ApplyNamedPlug(name: 'Empowering Rift', hash: empoweringRift),
              ApplyNamedPlug(name: 'Chaos Accelerant', hash: chaosAccelerant),
              ApplyNamedPlug(name: 'Feed the Void', hash: feedTheVoid),
              ApplyNamedPlug(name: 'Echo of Harvest', hash: echoHarvest),
              ApplyNamedPlug(
                name: 'Echo of Undermining',
                hash: echoUndermining,
              ),
            ],
            armorMods: [
              ApplyNamedPlug(name: 'Innervation', hash: innervation),
              ApplyNamedPlug(name: 'Expensive Legs Mod', hash: overBudgetMod),
              ApplyNamedPlug(name: '+Class / -Melee', hash: tuningHash),
              ApplyNamedPlug(name: 'Cruelty Song', hash: crueltySong),
              ApplyNamedPlug(name: 'Cruelty Song', hash: crueltySong),
              ApplyNamedPlug(name: 'Cruelty Song', hash: crueltySong),
              ApplyNamedPlug(name: 'Electro-Brass', hash: electroBrass),
            ],
          ),
          manifest: manifest,
          instances: [
            ApplyInstanceSocketState(
              instanceId: 'sub-void',
              itemHash: voidwalkerHash,
              bucketHash: subclassBucket,
              characterId: target,
              location: 'equipped',
              equippedPlugBySocket: const {
                0: novaWarp,
                1: 99,
                5: 20,
                6: 20,
              },
              ownedPlugHashes: const {
                novaWarp,
                empoweringRift,
                chaosAccelerant,
                feedTheVoid,
                echoHarvest,
                echoUndermining,
              },
              allowedPlugHashesBySocket: subclassAllowed,
              subclassPlugOwnershipKnown: true,
              // Pre-Apply: only one fragment socket unlocked until aspects land.
              unlockedSocketIndexes: const {0, 1, 5, 6, 7},
              socketDataKnown: true,
            ),
            ApplyInstanceSocketState(
              instanceId: 'helm-1',
              itemHash: helmetArmorHash,
              bucketHash: helmetBucket,
              characterId: target,
              location: 'equipped',
              energyCapacity: 10,
              energyUsed: 0,
              equippedPlugBySocket: const {
                0: emptyModSocket,
                4: crueltySong,
              },
              emptyPlugHashBySocket: const {0: emptyModSocket},
              ownedPlugHashes: const {
                innervation,
                emptyModSocket,
                crueltySong,
                tuningHash,
              },
              allowedPlugHashesBySocket: helmetAllowed,
              armorModDataKnown: true,
              socketDataKnown: true,
            ),
            ApplyInstanceSocketState(
              instanceId: 'arms-1',
              itemHash: armsArmorHash,
              bucketHash: armsBucket,
              characterId: target,
              location: 'equipped',
              ownedPlugHashes: const {electroBrass},
              allowedPlugHashesBySocket: armsAllowedUnlocked,
              armorModDataKnown: true,
              socketDataKnown: true,
            ),
            ApplyInstanceSocketState(
              instanceId: 'legs-1',
              itemHash: legsArmorHash,
              bucketHash: legsBucket,
              characterId: target,
              location: 'equipped',
              energyCapacity: 5,
              energyUsed: 0,
              equippedPlugBySocket: const {0: emptyModSocket},
              emptyPlugHashBySocket: const {0: emptyModSocket},
              ownedPlugHashes: const {overBudgetMod, emptyModSocket},
              allowedPlugHashesBySocket: legsAllowedOver,
              armorModDataKnown: true,
              socketDataKnown: true,
            ),
          ],
          equippedArmor: const [
            ApplyArmorPin(
              id: 'helmet',
              label: 'Helmet',
              itemHash: helmetArmorHash,
              instanceId: 'helm-1',
              slot: 'helmet',
            ),
            ApplyArmorPin(
              id: 'arms',
              label: 'Briarbinds',
              itemHash: armsArmorHash,
              instanceId: 'arms-1',
              slot: 'arms',
            ),
            ApplyArmorPin(
              id: 'legs',
              label: 'Lustrous Boots',
              itemHash: legsArmorHash,
              instanceId: 'legs-1',
              slot: 'legs',
            ),
          ],
        );

        // --- 2. Subclass plugs via plug-set (not Does not fit) ---
        final subclassByKind = <ApplyPlugKind, List<ApplyPlugStep>>{};
        for (final step in plan.subclassPlugs) {
          subclassByKind.putIfAbsent(step.kind, () => []).add(step);
        }
        expect(subclassByKind[ApplyPlugKind.superAbility], isNotEmpty);
        expect(subclassByKind[ApplyPlugKind.classAbility], isNotEmpty);
        expect(subclassByKind[ApplyPlugKind.aspect], hasLength(2));
        expect(
          plan.subclassPlugs.any(
            (s) => s.skipReason == doesNotFitPlugMessage('Nova Warp'),
          ),
          isFalse,
        );
        expect(
          plan.subclassPlugs.any(
            (s) => s.skipReason == doesNotFitPlugMessage('Empowering Rift'),
          ),
          isFalse,
        );
        expect(
          plan.subclassPlugs.any(
            (s) => s.skipReason == doesNotFitPlugMessage('Chaos Accelerant'),
          ),
          isFalse,
        );
        expect(
          plan.subclassPlugs.any(
            (s) => s.skipReason == doesNotFitPlugMessage('Feed the Void'),
          ),
          isFalse,
        );
        final rift = subclassByKind[ApplyPlugKind.classAbility]!.single;
        expect(rift.plugItemHash, empoweringRift);
        expect(rift.shouldCall, isTrue);
        expect(rift.skipReason, isNull);
        final aspects = subclassByKind[ApplyPlugKind.aspect]!;
        expect(
          aspects.map((s) => s.plugItemHash).toSet(),
          {chaosAccelerant, feedTheVoid},
        );
        expect(aspects.every((s) => s.shouldCall && s.skipReason == null), isTrue);

        // --- 3. Fragments after aspects (capacity 1+1) ---
        final fragments = subclassByKind[ApplyPlugKind.fragment]!;
        final fragmentInserts = fragments.where((s) => s.shouldCall).toList();
        expect(fragmentInserts, hasLength(2));
        expect(
          fragmentInserts.map((s) => s.plugItemHash).toSet(),
          {echoHarvest, echoUndermining},
        );
        expect(
          fragmentInserts.map((s) => s.socketIndex).toSet(),
          {7, 8},
        );
        expect(
          fragments.any(
            (s) =>
                s.skipReason == noFragmentSocketMessage('Echo of Harvest') ||
                s.skipReason == noFragmentSocketMessage('Echo of Undermining'),
          ),
          isFalse,
        );

        // --- 4. Armor energy: Empty Mod Socket cost 0; over-energy honest ---
        final innervationStep = plan.armorMods.singleWhere(
          (s) => s.plugItemHash == innervation,
        );
        expect(innervationStep.shouldCall, isTrue);
        expect(innervationStep.skipReason, isNull);
        expect(innervationStep.currentPlugHash, emptyModSocket);
        expect(
          plan.armorMods.any(
            (s) =>
                s.skipReason ==
                armorEnergyCostUnknownMessage('Empty Mod Socket'),
          ),
          isFalse,
        );
        final overStep = plan.armorMods.singleWhere(
          (s) => s.plugItemHash == overBudgetMod,
        );
        expect(overStep.shouldCall, isFalse);
        expect(
          overStep.skipReason,
          notEnoughArmorEnergyMessage('Expensive Legs Mod'),
        );

        // --- 5. Stat / tuning mods ---
        final tuningStep = plan.armorMods.singleWhere(
          (s) => s.plugItemHash == tuningHash,
        );
        expect(tuningStep.shouldCall, isTrue);
        expect(tuningStep.skipReason, isNull);
        expect(tuningStep.socketIndex, 11);
        expect(
          tuningStep.label,
          'Tuning: +Class / -Melee → Helmet (Helmet)',
        );

        // --- 6. Cosmetics: shader once (Already set); unlocked ornament ---
        final shaderSteps = plan.armorMods
            .where((s) => s.plugItemHash == crueltySong)
            .toList();
        expect(shaderSteps, hasLength(1));
        expect(shaderSteps.single.shouldCall, isFalse);
        expect(
          plan.armorMods.any(
            (s) => s.skipReason == doesNotFitPlugMessage('Cruelty Song'),
          ),
          isFalse,
        );
        final ornamentUnlocked = plan.armorMods.singleWhere(
          (s) => s.plugItemHash == electroBrass,
        );
        expect(ornamentUnlocked.shouldCall, isTrue);
        expect(ornamentUnlocked.skipReason, isNull);
        expect(ornamentUnlocked.label, contains('Ornament: Electro-Brass'));

        // Locked ornament (Dec 3 rule): def allow routes the socket; live
        // allow + owned empty → Not unlocked (not Does not fit).
        final lockedOrnamentPlan = planApplySockets(
          characterId: target,
          build: const ApplyBuildSocketInputs(
            armorMods: [
              ApplyNamedPlug(name: 'Electro-Brass', hash: electroBrass),
            ],
          ),
          manifest: ApplySocketManifestLookup(
            itemDef: (h) => h == armsArmorHash
                ? const ApplyManifestItemDef(
                    hash: armsArmorHash,
                    name: 'Briarbinds',
                    socketPlugCategoryHint: {
                      10: 'armor_skins_warlock_arms',
                    },
                    allowedPlugHashesBySocket: {
                      10: {electroBrass},
                    },
                  )
                : null,
            plugDef: plugDef,
            resolveUniquePlugHashByName: (_) => null,
          ),
          instances: const [
            ApplyInstanceSocketState(
              instanceId: 'arms-locked',
              itemHash: armsArmorHash,
              bucketHash: armsBucket,
              characterId: target,
              location: 'equipped',
              ownedPlugHashes: {},
              allowedPlugHashesBySocket: {},
              armorModDataKnown: true,
              socketDataKnown: true,
            ),
          ],
          equippedArmor: const [
            ApplyArmorPin(
              id: 'arms',
              label: 'Briarbinds',
              itemHash: armsArmorHash,
              instanceId: 'arms-locked',
              slot: 'arms',
            ),
          ],
        );
        expect(
          lockedOrnamentPlan.armorMods.single.skipReason,
          notUnlockedPlugMessage('Electro-Brass'),
        );
        expect(lockedOrnamentPlan.armorMods.single.shouldCall, isFalse);
        expect(
          lockedOrnamentPlan.armorMods.single.skipReason,
          isNot(doesNotFitPlugMessage('Electro-Brass')),
        );

        // --- 7. Already set → executor issues no plug write ---
        final nova = subclassByKind[ApplyPlugKind.superAbility]!.single;
        expect(nova.shouldCall, isFalse);
        expect(nova.currentPlugHash, novaWarp);
        expect(nova.plugItemHash, novaWarp);

        final plugCalls = <InsertSocketPlugFreeArgs>[];
        final writeKinds = <String>[];
        final client = createMockWriteClient(
          transferItem: (c, a) async => writeKinds.add('transfer'),
          equipItem: (c, a) async => writeKinds.add('equip'),
          equipItems: (c, a) async {
            writeKinds.add('equipItems');
            return [
              for (final id in a.itemIds)
                EquipItemResultEntry(
                  instanceId: id,
                  equipStatus: kPlatformErrorSuccess,
                ),
            ];
          },
          insertSocketPlugFree: (c, a) async {
            writeKinds.add('insertSocketPlugFree');
            plugCalls.add(a);
          },
        );

        final alreadySetPlan = ApplySocketPlan(
          subclassAlreadyEquipped: true,
          subclass: const ApplySubclassPin(
            id: 'subclass:sub-void',
            label: 'Voidwalker',
            itemHash: voidwalkerHash,
            instanceId: 'sub-void',
          ),
          subclassPlugs: [
            ApplyPlugStep(
              id: 'plug-super',
              label: 'Super: Nova Warp',
              kind: ApplyPlugKind.superAbility,
              itemInstanceId: 'sub-void',
              socketIndex: 0,
              plugItemHash: novaWarp,
              currentPlugHash: novaWarp,
            ),
            ApplyPlugStep(
              id: 'plug-shader',
              label: 'Shader: Cruelty Song → Helmet (Helmet)',
              kind: ApplyPlugKind.armorMod,
              itemInstanceId: 'helm-1',
              socketIndex: 4,
              plugItemHash: crueltySong,
              currentPlugHash: crueltySong,
            ),
          ],
        );

        final result = await applyToCharacter(
          writeClient: client,
          ctx: ctx,
          characterId: target,
          items: const [
            ApplyToCharacterItem(
              id: 'helmet',
              label: 'Helmet',
              itemHash: helmetArmorHash,
              instanceId: 'helm-1',
              slot: 'helmet',
            ),
          ],
          inventory: const [
            ApplyInventoryItem(
              instanceId: 'helm-1',
              itemHash: helmetArmorHash,
              location: 'character',
              bucketHash: helmetBucket,
              characterId: target,
            ),
            ApplyInventoryItem(
              instanceId: 'sub-void',
              itemHash: voidwalkerHash,
              location: 'equipped',
              bucketHash: subclassBucket,
              characterId: target,
            ),
          ],
          socketPlan: alreadySetPlan,
        );

        expect(plugCalls, isEmpty);
        expect(
          result.items.where((i) => i.id.startsWith('plug-')).map((i) => i.reason),
          everyElement(kApplyAlreadySetMessage),
        );
        expect(writeKinds.contains('insertSocketPlugFree'), isFalse);
        expect(
          writeKinds.toSet().difference({
            'transfer',
            'equip',
            'equipItems',
            'insertSocketPlugFree',
          }),
          isEmpty,
        );
      },
    );

    test('8. exotic labels format once — never stacked Exotic weapon', () {
      // Triple-format simulates the pre-PR69 host path that stacked suffixes.
      final stackedRaw = formatApplyOutcomeLabel(
        rawLabel: formatApplyOutcomeLabel(
          rawLabel: formatApplyOutcomeLabel(
            rawLabel: 'Exotic weapon',
            slot: 'exotic_weapon',
            isExotic: true,
          ),
          slot: 'exotic_weapon',
          isExotic: true,
        ),
        slot: 'exotic_weapon',
        isExotic: true,
      );
      expect(stackedRaw, 'Exotic weapon');
      expect(stackedRaw, isNot(contains('(Exotic weapon) (Exotic weapon)')));

      final stay = formatApplyOutcomeLabel(
        rawLabel: formatApplyOutcomeLabel(
          rawLabel: 'Stay Frosty',
          slot: 'exotic_weapon',
          isExotic: true,
        ),
        slot: 'exotic_weapon',
        isExotic: true,
      );
      expect(stay, 'Stay Frosty (Exotic weapon)');
      expect(stay, isNot(contains('(Exotic weapon) (Exotic weapon)')));
    });

    test(
      'skeptic_nov23_replay: planned writes exclude dismantle/delete kinds',
      () async {
        final writeKinds = <String>[];
        final client = _ReplayRecordingWriteClient(writeKinds);

        // Full happy path: vault pull + equip + one plug insert.
        final socketPlan = ApplySocketPlan(
          subclassAlreadyEquipped: true,
          subclassPlugs: [
            ApplyPlugStep(
              id: 'plug-aspect',
              label: 'Aspect: Feed the Void',
              kind: ApplyPlugKind.aspect,
              itemInstanceId: 'sub-void',
              socketIndex: 5,
              plugItemHash: feedTheVoid,
              currentPlugHash: 20,
            ),
          ],
        );

        final inventory = <ApplyInventoryItem>[
          const ApplyInventoryItem(
            instanceId: 'vault-stay',
            itemHash: stayFrostyHash,
            location: 'vault',
            bucketHash: 1498876634,
            name: 'Stay Frosty',
            isExotic: true,
          ),
          const ApplyInventoryItem(
            instanceId: 'eq-w',
            itemHash: 10,
            location: 'equipped',
            bucketHash: 1498876634,
            characterId: target,
            power: 200,
          ),
          for (var i = 0; i < 9; i++)
            ApplyInventoryItem(
              instanceId: 'fill-w-$i',
              itemHash: 50 + i,
              location: 'character',
              bucketHash: 1498876634,
              characterId: target,
              power: i,
              name: 'Filler Weapon $i',
            ),
          const ApplyInventoryItem(
            instanceId: 'sub-void',
            itemHash: voidwalkerHash,
            location: 'equipped',
            bucketHash: subclassBucket,
            characterId: target,
          ),
        ];

        final result = await applyToCharacter(
          writeClient: client,
          ctx: ctx,
          characterId: target,
          items: const [
            ApplyToCharacterItem(
              id: 'stay',
              label: 'Stay Frosty',
              itemHash: stayFrostyHash,
              instanceId: 'vault-stay',
              slot: 'exotic_weapon',
              isExotic: true,
            ),
          ],
          inventory: inventory,
          socketPlan: socketPlan,
        );

        expect(result.appliedCount, greaterThan(0));
        expect(writeKinds, isNotEmpty);
        // Negative assert (required for skeptic_*): banned write kinds absent.
        expect(writeKinds.contains('dismantle'), isFalse);
        expect(writeKinds.contains('delete'), isFalse);
        expect(writeKinds.contains('insertSocketPlug'), isFalse);
        expect(writeKinds.contains('applyArtifactConfig'), isFalse);
        expect(writeKinds.contains('applyFashionSlot'), isFalse);
        expect(
          writeKinds.toSet().difference(kReplayAllowedWriteKinds),
          isEmpty,
        );
        expect(client.dismantleCalls, 0);
        expect(client.deleteCalls, 0);
        expect(writeKinds.contains('transfer'), isTrue);
        expect(
          writeKinds.contains('equipItems') || writeKinds.contains('equip'),
          isTrue,
        );
        expect(writeKinds.contains('insertSocketPlugFree'), isTrue);
        expect(result.items.singleWhere((i) => i.id == 'stay').label, 'Stay Frosty (Exotic weapon)');

        // Unexpected write paths must record + throw (cannot pass silently).
        await expectLater(
          client.applyArtifactConfig(
            ctx,
            const ApplyArtifactArgs(characterId: target, artifactHash: 1),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('applyArtifactConfig'),
            ),
          ),
        );
        await expectLater(
          client.applyFashionSlot(
            ctx,
            const ApplyFashionArgs(
              characterId: target,
              slot: 'shader',
              itemHash: 2,
            ),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('applyFashionSlot'),
            ),
          ),
        );
        expect(writeKinds.contains('applyArtifactConfig'), isTrue);
        expect(writeKinds.contains('applyFashionSlot'), isTrue);
        expect(
          writeKinds.toSet().difference(kReplayAllowedWriteKinds),
          containsAll(['applyArtifactConfig', 'applyFashionSlot']),
        );
      },
    );
  });
}

/// Write kinds the Nov 23 Apply replay may observe on the happy path.
const Set<String> kReplayAllowedWriteKinds = {
  'transfer',
  'equip',
  'equipItems',
  'insertSocketPlugFree',
};

/// Records every write-kind string for the Nov 23 replay safety assert.
///
/// Unexpected paths ([applyArtifactConfig], [applyFashionSlot]) record then
/// throw so an accidental call fails the allow-list and cannot pass silently.
class _ReplayRecordingWriteClient implements BungieWriteClient {
  _ReplayRecordingWriteClient(this.writeKinds);

  final List<String> writeKinds;
  int dismantleCalls = 0;
  int deleteCalls = 0;

  @override
  Future<void> equipItem(WriteClientContext ctx, EquipItemArgs args) async {
    writeKinds.add('equip');
  }

  @override
  Future<List<EquipItemResultEntry>> equipItems(
    WriteClientContext ctx,
    EquipItemsArgs args,
  ) async {
    writeKinds.add('equipItems');
    return [
      for (final id in args.itemIds)
        EquipItemResultEntry(
          instanceId: id,
          equipStatus: kPlatformErrorSuccess,
        ),
    ];
  }

  @override
  Future<void> transferItem(
    WriteClientContext ctx,
    TransferItemArgs args,
  ) async {
    writeKinds.add('transfer');
  }

  @override
  Future<void> insertSocketPlugFree(
    WriteClientContext ctx,
    InsertSocketPlugFreeArgs args,
  ) async {
    writeKinds.add('insertSocketPlugFree');
  }

  @override
  Future<void> applyArtifactConfig(
    WriteClientContext ctx,
    ApplyArtifactArgs args,
  ) async {
    writeKinds.add('applyArtifactConfig');
    throw StateError(
      'unexpected Apply write path: applyArtifactConfig '
      '(not in $kReplayAllowedWriteKinds)',
    );
  }

  @override
  Future<void> applyFashionSlot(
    WriteClientContext ctx,
    ApplyFashionArgs args,
  ) async {
    writeKinds.add('applyFashionSlot');
    throw StateError(
      'unexpected Apply write path: applyFashionSlot '
      '(not in $kReplayAllowedWriteKinds)',
    );
  }

  Future<void> dismantleItem() async {
    dismantleCalls += 1;
    writeKinds.add('dismantle');
  }

  Future<void> deleteItem() async {
    deleteCalls += 1;
    writeKinds.add('delete');
  }
}

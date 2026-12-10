/// Goldens for Builds new-UI manifest icons (subclass tab + grid card).
///
/// Icons: production resolves OfflineCatalog / DIM `icon` paths through
/// [NewUiBungieIcon] → packaged bungie-content → bungie.net CDN. Goldens wrap
/// [wrapWithSyntheticNewUiIcons] so every resolved path paints a synthetic PNG
/// (no network) and the End-validation screenshots show icons in every tile.
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_build_card.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_subclass_tab.dart';
import 'package:destiny2_windows_host/new_ui/detail/subclass_plug_presentation.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'support/new_ui_icon_test_harness.dart';

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Arc',
  superLabel: 'Chaos Reach',
  exoticArmor: 'Vesper of Radius',
  exoticWeapon: 'Barrow-Dyad',
  synergy: null,
  duplicateSuffix: null,
  sourceName: 'Synth Arc Warlock',
);

const _kArmorIcon =
    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png';
const _kWeaponIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_ceb2f6197dccf3958bb31cc783eb97a0.png';
const _kSuperIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_2a1773e10968f2d088b97c22b22bba9e.png';
const _kClassIcon =
    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png';
const _kJumpIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_092d066688b879c807c3b460afdd61e6.png';
const _kMeleeIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_ceb2f6197dccf3958bb31cc783eb97a0.png';
const _kGrenadeIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_b2fe51a94f3533f97079dfa0d27a4096.png';
const _kAspectIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_530c4c3e7981dc2aefd24fd3293482bf.png';
const _kFragmentIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_3385a924fd3ccb92c343ade19f19a370.png';

/// Descriptions + icons as produced by [resolveSubclassPlugPresentations]
/// against OfflineCatalog / DIM (synthetic catalog rows below).
final _catalogForResolver = <CatalogItem>[
  const CatalogItem(
    hash: 1001,
    name: 'Chaos Reach',
    icon: _kSuperIcon,
    description: 'Hurl a beam of Arc energy.',
    isExotic: false,
    sourceStore: 'abilities',
  ),
  const CatalogItem(
    hash: 1002,
    name: 'Healing Rift',
    icon: _kClassIcon,
    description: 'Conjure a well of Light that heals allies.',
    isExotic: false,
    sourceStore: 'abilities',
  ),
  const CatalogItem(
    hash: 1003,
    name: 'Strafe Glide',
    icon: _kJumpIcon,
    description: 'Jump while airborne to activate glide.',
    isExotic: false,
    sourceStore: 'abilities',
  ),
  const CatalogItem(
    hash: 1004,
    name: 'Ballistic Slam Melee',
    icon: _kMeleeIcon,
    description: 'Slam into the ground dealing Arc damage.',
    isExotic: false,
    sourceStore: 'abilities',
  ),
  const CatalogItem(
    hash: 1005,
    name: 'Pulse Grenade',
    icon: _kGrenadeIcon,
    description: 'A grenade that periodically damages enemies.',
    isExotic: false,
    sourceStore: 'abilities',
  ),
  const CatalogItem(
    hash: 2001,
    name: 'Electrostatic Mind',
    icon: _kAspectIcon,
    description: 'Defeating targets creates Ionic Traces.',
    isExotic: false,
    sourceStore: 'aspects',
  ),
  const CatalogItem(
    hash: 3001,
    name: 'Spark of Discharge',
    icon: _kFragmentIcon,
    description: 'Arc weapon final blows create an Ionic Trace.',
    isExotic: false,
    sourceStore: 'fragments',
  ),
];

MockBuild _cardBuild() {
  return MockBuild(
    id: 'golden-card-1',
    name: 'Synth Arc Warlock',
    subclass: 'Arc',
    exoticArmor: 'Vesper of Radius',
    exoticWeapon: 'Barrow-Dyad',
    creator: 'synth',
    slots: const [],
    loop: 'Cast Super, keep Ionic Traces flowing.',
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [
      MockStatTotal(id: MockStatId.grenade, value: 120),
      MockStatTotal(id: MockStatId.weapons, value: 110),
      MockStatTotal(id: MockStatId.superAbility, value: 90),
      MockStatTotal(id: MockStatId.melee, value: 70),
      MockStatTotal(id: MockStatId.health, value: 60),
      MockStatTotal(id: MockStatId.classAbility, value: 50),
    ],
  );
}

ThemeData _theme(Brightness brightness) {
  GoogleFonts.config.allowRuntimeFetching = false;
  final base = buildFlapTheme(brightness: brightness);
  return base.copyWith(
    extensions: <ThemeExtension<dynamic>>[
      brightness == Brightness.dark ? NewUiTokens.dark : NewUiTokens.light,
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSyntheticNewUiIcons);

  testWidgets('subclass tab with manifest icons dark golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final theme = _theme(Brightness.dark);

    final abilities = resolveSubclassPlugPresentations(
      names: const [
        'Chaos Reach',
        'Healing Rift',
        'Strafe Glide',
        'Ballistic Slam Melee',
        'Pulse Grenade',
      ],
      catalogItems: _catalogForResolver,
      preferStore: 'abilities',
    );
    final aspects = resolveSubclassPlugPresentations(
      names: const ['Electrostatic Mind'],
      catalogItems: _catalogForResolver,
      preferStore: 'aspects',
    );
    final fragments = resolveSubclassPlugPresentations(
      names: const ['Spark of Discharge'],
      catalogItems: _catalogForResolver,
      preferStore: 'fragments',
    );

    await tester.pumpWidget(
      wrapWithSyntheticNewUiIcons(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: NewUiSubclassTab(
              subclass: 'Arc',
              abilities: abilities,
              aspects: aspects,
              fragments: fragments,
              rankBySynergy: false,
              onSynergyChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    for (final id in ['super', 'class', 'jump', 'melee', 'grenade']) {
      await expectResolvedIconImage(
        tester,
        find.byKey(Key('new_ui_subclass_slot_icon_$id')),
      );
    }
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_subclass_aspects_icon_0')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_subclass_fragments_icon_0')),
    );
    expect(find.text('Hurl a beam of Arc energy.'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/manifest_icons_subclass_dark.png'),
    );
  });

  testWidgets('grid card with subclass + stat icons dark golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final theme = _theme(Brightness.dark);
    await tester.pumpWidget(
      wrapWithSyntheticNewUiIcons(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: NewUiBuildCard(
                  loadout: _cardBuild(),
                  derivedName: _derived,
                  exoticArmorIconPath: _kArmorIcon,
                  exoticWeaponIconPath: _kWeaponIcon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_build_card_subclass_icon_golden-card-1')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_subclass_chip_icon_arc')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_focus_stat_icon_grenade')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_focus_stat_icon_weapons')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_focus_stat_icon_super')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_exotic_tile_icon_exotic_armor')),
    );
    await expectResolvedIconImage(
      tester,
      find.byKey(const Key('new_ui_exotic_tile_icon_exotic_weapon')),
    );
    // Letter fallbacks must not appear when icons resolve.
    expect(find.text('G'), findsNothing);
    expect(find.text('W'), findsNothing);
    expect(find.text('S'), findsNothing);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/manifest_icons_grid_card_dark.png'),
    );
  });
}

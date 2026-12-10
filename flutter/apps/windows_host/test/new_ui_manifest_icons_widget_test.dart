/// Widget coverage for Builds new-UI manifest icons + descriptions.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_build_card.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_focus_stat_chip.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_subclass_chip.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_subclass_tab.dart';
import 'package:destiny2_windows_host/new_ui/detail/subclass_plug_presentation.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Prefer basenames already shipped in destiny2_ui_flutter bungie-content assets
// (element / frame art) so offline widget tests resolve without CDN.
const _kArmorIcon =
    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png';
const _kSuperIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_2a1773e10968f2d088b97c22b22bba9e.png';
const _kMeleeIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_ceb2f6197dccf3958bb31cc783eb97a0.png';
const _kGrenadeIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_092d066688b879c807c3b460afdd61e6.png';
const _kAspectIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_b2fe51a94f3533f97079dfa0d27a4096.png';
const _kFragmentIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_530c4c3e7981dc2aefd24fd3293482bf.png';
const _kClassIcon =
    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png';
const _kJumpIcon =
    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_092d066688b879c807c3b460afdd61e6.png';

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

MockBuild _arcBuild() {
  return MockBuild(
    id: 'icons-arc-1',
    name: 'Synth Arc Warlock',
    subclass: 'Arc',
    exoticArmor: 'Vesper of Radius',
    exoticWeapon: 'Barrow-Dyad',
    creator: 'synth',
    slots: const [],
    loop: 'Cast Super, shoot, rinse.',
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

ThemeData _theme() {
  return buildFlapTheme(brightness: Brightness.dark).copyWith(
    extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'detail header shows exotic armor icon when path resolves; subclass chip has icon',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: NewUiBuildDetailPage(
              build: _arcBuild(),
              derivedName: _derived,
              onApply: () {},
              applyEnabled: false,
              exoticArmorIconPath: _kArmorIcon,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('new_ui_detail_exotic_armor_icon')),
        findsOneWidget,
      );
      expect(find.byType(BungieContentIcon), findsWidgets);
      expect(
        find.byKey(const Key('new_ui_subclass_chip_icon_arc')),
        findsOneWidget,
      );
      expect(find.byType(DestinyOfficialIcon), findsWidgets);
    },
  );

  testWidgets(
    'subclass tab shows icons + non-empty description lines for abilities/aspects/fragments',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: NewUiSubclassTab(
              subclass: 'Arc',
              abilities: const [
                SubclassPlugPresentation(
                  name: 'Chaos Reach',
                  iconPath: _kSuperIcon,
                  description: 'Hurl a beam of Arc energy.',
                ),
                SubclassPlugPresentation(
                  name: 'Healing Rift',
                  iconPath: _kClassIcon,
                  description: 'Conjure a well of Light that heals allies.',
                ),
                SubclassPlugPresentation(
                  name: 'Strafe Glide',
                  iconPath: _kJumpIcon,
                  description: 'Jump while airborne to activate glide.',
                ),
                SubclassPlugPresentation(
                  name: 'Ballistic Slam Melee',
                  iconPath: _kMeleeIcon,
                  description: 'Slam into the ground dealing Arc damage.',
                ),
                SubclassPlugPresentation(
                  name: 'Pulse Grenade',
                  iconPath: _kGrenadeIcon,
                  description: 'A grenade that periodically damages enemies.',
                ),
              ],
              aspects: const [
                SubclassPlugPresentation(
                  name: 'Electrostatic Mind',
                  iconPath: _kAspectIcon,
                  description: 'Defeating targets creates Ionic Traces.',
                ),
              ],
              fragments: const [
                SubclassPlugPresentation(
                  name: 'Spark of Discharge',
                  iconPath: _kFragmentIcon,
                  description: 'Arc weapon final blows create an Ionic Trace.',
                ),
              ],
              rankBySynergy: false,
              onSynergyChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      const expectedAbilityDescriptions = <String, String>{
        'super': 'Hurl a beam of Arc energy.',
        'class': 'Conjure a well of Light that heals allies.',
        'jump': 'Jump while airborne to activate glide.',
        'melee': 'Slam into the ground dealing Arc damage.',
        'grenade': 'A grenade that periodically damages enemies.',
      };
      for (final entry in expectedAbilityDescriptions.entries) {
        expect(
          find.byKey(Key('new_ui_subclass_slot_icon_${entry.key}')),
          findsOneWidget,
        );
        final desc = tester.widget<Text>(
          find.byKey(Key('new_ui_subclass_slot_desc_${entry.key}')),
        );
        expect(desc.data, entry.value);
      }

      expect(
        find.byKey(const Key('new_ui_subclass_aspects_icon_0')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('new_ui_subclass_aspects_desc_0')),
            )
            .data,
        'Defeating targets creates Ionic Traces.',
      );
      expect(
        find.byKey(const Key('new_ui_subclass_fragments_icon_0')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('new_ui_subclass_fragments_desc_0')),
            )
            .data,
        'Arc weapon final blows create an Ionic Trace.',
      );
    },
  );

  testWidgets(
    'unresolved icons fall back to text without exceptions',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: NewUiBuildDetailPage(
                    build: _arcBuild().copyWith(subclass: 'UnknownElement'),
                    derivedName: _derived,
                    onApply: () {},
                    applyEnabled: false,
                    // Hostile path: widget mounts but resolveUrl rejects CDN.
                    exoticArmorIconPath: 'https://evil.example/x.png',
                    subclassAbilities: subclassPlugsFromNames(const [
                      'Mystery Super',
                      'Mystery Rift',
                    ]),
                    subclassAspects: subclassPlugsFromNames(const [
                      'Mystery Aspect',
                    ]),
                    subclassFragments: subclassPlugsFromNames(const [
                      'Mystery Fragment',
                    ]),
                    initialTab: NewUiDetailTab.subclass,
                  ),
                ),
                const NewUiSubclassChip(subclass: 'NotARealElement'),
                const NewUiFocusStatChip(label: 'NotAStat', value: 40),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final exotic = find.byKey(const Key('new_ui_detail_exotic_armor_icon'));
      expect(exotic, findsOneWidget);
      expect(
        BungieContentIcon.resolveUrl('https://evil.example/x.png'),
        isNull,
      );
      expect(
        find.descendant(of: exotic, matching: find.byType(Image)),
        findsNothing,
      );
      expect(find.text('NotARealElement'), findsOneWidget);
      expect(
        find.byKey(const Key('new_ui_subclass_chip_icon_notarealelement')),
        findsNothing,
      );
      expect(find.text('NotAStat'), findsOneWidget);
      expect(
        find.byKey(const Key('new_ui_focus_stat_icon_notastat')),
        findsNothing,
      );
      expect(find.text('Mystery Super'), findsOneWidget);
      expect(find.text('Mystery Aspect'), findsOneWidget);
      expect(find.text('Mystery Fragment'), findsOneWidget);
      // Name-only plugs keep the prior "From the DIM link" caption.
      expect(find.text('From the DIM link'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'grid card shows subclass icon and focus-stat icons',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: NewUiBuildCard(
                  loadout: _arcBuild(),
                  derivedName: _derived,
                  exoticArmorIconPath: _kArmorIcon,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('new_ui_build_card_subclass_icon_icons-arc-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('new_ui_subclass_chip_icon_arc')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('new_ui_focus_stat_icon_grenade')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('new_ui_focus_stat_icon_weapons')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('new_ui_focus_stat_icon_super')),
        findsOneWidget,
      );
    },
  );

  test('resolveSubclassPlugPresentations prefers hash then catalog description',
      () {
    const catalog = <CatalogItem>[
      CatalogItem(
        hash: 501,
        name: 'Pulse Grenade',
        icon: _kGrenadeIcon,
        description: 'A grenade that periodically damages enemies in an area.',
        isExotic: false,
        sourceStore: 'abilities',
      ),
      CatalogItem(
        hash: 601,
        name: 'Electrostatic Mind',
        icon: _kAspectIcon,
        description: 'Defeating targets creates Ionic Traces.',
        isExotic: false,
        sourceStore: 'aspects',
      ),
    ];
    final resolved = resolveSubclassPlugPresentations(
      names: const ['Pulse Grenade', 'Electrostatic Mind', 'Missing Plug'],
      dimPlugs: const [
        CachedDimNamedHash(
          hash: 501,
          name: 'Pulse Grenade',
          description: 'DIM override grenade text.',
        ),
        CachedDimNamedHash(hash: 601, name: 'Electrostatic Mind'),
      ],
      catalogItems: catalog,
      preferStore: 'abilities',
    );
    expect(resolved, hasLength(3));
    expect(resolved[0].iconPath, _kGrenadeIcon);
    expect(resolved[0].description, 'DIM override grenade text.');
    expect(resolved[1].iconPath, _kAspectIcon);
    expect(resolved[1].description, 'Defeating targets creates Ionic Traces.');
    expect(resolved[2].iconPath, isNull);
    expect(resolved[2].description, isEmpty);
  });
}

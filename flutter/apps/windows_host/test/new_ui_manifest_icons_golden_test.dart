/// Goldens for Builds new-UI manifest icons (subclass tab + grid card).
@Tags(['ui_polish_golden'])
library;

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

  testWidgets('subclass tab with manifest icons dark golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final theme = _theme(Brightness.dark);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: NewUiSubclassTab(
            subclass: 'Arc',
            // Offline golden evidence uses element PNGs already shipped in
            // destiny2_ui_flutter (stand-ins for ability art).
            abilities: const [
              SubclassPlugPresentation(
                name: 'Chaos Reach',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_092d066688b879c807c3b460afdd61e6.png',
                description: 'Hurl a beam of Arc energy.',
              ),
              SubclassPlugPresentation(
                name: 'Healing Rift',
                iconPath:
                    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png',
                description: 'Conjure a well of Light that heals allies.',
              ),
              SubclassPlugPresentation(
                name: 'Strafe Glide',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_092d066688b879c807c3b460afdd61e6.png',
                description: 'Jump while airborne to activate glide.',
              ),
              SubclassPlugPresentation(
                name: 'Ballistic Slam Melee',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_ceb2f6197dccf3958bb31cc783eb97a0.png',
                description: 'Slam into the ground dealing Arc damage.',
              ),
              SubclassPlugPresentation(
                name: 'Pulse Grenade',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_b2fe51a94f3533f97079dfa0d27a4096.png',
                description: 'A grenade that periodically damages enemies.',
              ),
            ],
            aspects: const [
              SubclassPlugPresentation(
                name: 'Electrostatic Mind',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_530c4c3e7981dc2aefd24fd3293482bf.png',
                description: 'Defeating targets creates Ionic Traces.',
              ),
            ],
            fragments: const [
              SubclassPlugPresentation(
                name: 'Spark of Discharge',
                iconPath:
                    '/common/destiny2_content/icons/DestinyDamageTypeDefinition_2a1773e10968f2d088b97c22b22bba9e.png',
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
    expect(find.byKey(const Key('new_ui_subclass_slot_icon_super')), findsOneWidget);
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
                exoticArmorIconPath:
                    '/common/destiny2_content/icons/fab506e62fa4f188bfe2fb6d56b39614.png',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('new_ui_build_card_subclass_icon_golden-card-1')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('new_ui_focus_stat_icon_grenade')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/manifest_icons_grid_card_dark.png'),
    );
  });
}

/// Goldens for Builds new-UI manifest icons (subclass tab + grid card).
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_icon_paths.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_build_card.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_subclass_tab.dart';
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
            // Icon paths are real DestinyStatDefinition / element basenames that
            // ship under destiny2_ui_flutter assets (offline golden evidence).
            abilities: const [
              SubclassPlugPresentation(
                name: 'Chaos Reach',
                iconPath:
                    '/common/destiny2_content/icons/585ae4ede9c3da96b34086fccccdc8cd.png',
                description: 'Hurl a beam of Arc energy.',
              ),
              SubclassPlugPresentation(
                name: 'Healing Rift',
                iconPath:
                    '/common/destiny2_content/icons/7eb845acb5b3a4a9b7e0b2f05f5c43f1.png',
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
                    '/common/destiny2_content/icons/fa534aca76d7f2d7e7b4ba4df4271b42.png',
                description: 'Slam into the ground dealing Arc damage.',
              ),
              SubclassPlugPresentation(
                name: 'Pulse Grenade',
                iconPath:
                    '/common/destiny2_content/icons/065cdaabef560e5808e821cefaeaa22c.png',
                description: 'A grenade that periodically damages enemies.',
              ),
            ],
            aspects: const [
              SubclassPlugPresentation(
                name: 'Electrostatic Mind',
                iconPath:
                    '/common/destiny2_content/icons/bc69675acdae9e6b9a68a02fb4d62e07.png',
                description: 'Defeating targets creates Ionic Traces.',
              ),
            ],
            fragments: const [
              SubclassPlugPresentation(
                name: 'Spark of Discharge',
                iconPath:
                    '/common/destiny2_content/icons/717b8b218cc14325a54869bef21d2964.png',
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

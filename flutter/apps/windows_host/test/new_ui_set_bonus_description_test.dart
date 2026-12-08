import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_set_bonus_descriptions.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_set_bonuses_panel.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic CODA 2pc perk description (catalog shape; not live inventory).
const kCoda2PcDescription =
    'Final blows with Light weapons grants stacks of Light Polarity, which '
    'grants Grenade stat. Final blows with Darkness or Kinetic weapons grants '
    'stacks of Dark Polarity, which grants stacks of Melee stat.';

/// Synthetic Seventh Seraph 2pc perk description (mockup-sets.png).
const kSeventhSeraph2PcDescription =
    'Final blows with area-of-effect damage, Solar abilities, Seventh Seraph '
    'weapons, or IKELOS weapons grant Warmind Charges. Each stack of Warmind '
    'Charge increases your Weapons and Grenade stats.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('setBonusDescriptionsFromFamilyRows keeps blank descriptions out', () {
    final map = setBonusDescriptionsFromFamilyRows(
      families: [
        (
          name: 'CODA',
          twoPcDescription: kCoda2PcDescription,
          fourPcDescription: '',
        ),
        (
          name: 'Seventh Seraph',
          twoPcDescription: '  ',
          fourPcDescription: 'Known 4pc text',
        ),
      ],
    );
    expect(map[setBonusDescriptionKey('CODA', 2)], kCoda2PcDescription);
    expect(map.containsKey(setBonusDescriptionKey('CODA', 4)), isFalse);
    expect(
      map.containsKey(setBonusDescriptionKey('Seventh Seraph', 2)),
      isFalse,
    );
    expect(
      map[setBonusDescriptionKey('Seventh Seraph', 4)],
      'Known 4pc text',
    );
  });

  test('catalogPiecesBucket maps 2–3 to 2pc and ≥4 to 4pc', () {
    expect(catalogPiecesBucket(2), 2);
    expect(catalogPiecesBucket(3), 2);
    expect(catalogPiecesBucket(4), 4);
    expect(catalogPiecesBucket(5), 4);
    expect(
      setBonusDescriptionKey('CODA', 3),
      setBonusDescriptionKey('CODA', 2),
    );
  });

  test('pieces=3 2pc bonus resolves the 2pc catalog description', () {
    final map = {
      setBonusDescriptionKey('CODA', 2): kCoda2PcDescription,
    };
    final line = setBonusDescriptionFor(
      bonus: const MockSetBonus(
        setId: 'set_a',
        setName: 'CODA',
        pieces: 3,
        tier: '2pc',
        text: 'Between Poles · CODA',
      ),
      descriptionsBySetAndPieces: map,
    );
    expect(line, kCoda2PcDescription);
  });

  testWidgets('set bonus with catalog description renders that text',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiSetBonusesPanel(
            active: const [
              MockSetBonus(
                setId: 'set_a',
                setName: 'CODA',
                pieces: 2,
                tier: '2pc',
                text: 'Between Poles · CODA',
              ),
            ],
            descriptionsBySetAndPieces: {
              setBonusDescriptionKey('CODA', 2): kCoda2PcDescription,
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Between Poles · CODA'), findsOneWidget);
    expect(find.text('CODA'), findsOneWidget);
    expect(find.text(kCoda2PcDescription), findsOneWidget);
    expect(
      find.byKey(const Key('new_ui_set_bonus_desc_set_a_2pc')),
      findsOneWidget,
    );
  });

  testWidgets('2pc bonus with pieces=3 still shows 2pc description',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiSetBonusesPanel(
            active: const [
              MockSetBonus(
                setId: 'set_opt',
                setName: 'CODA',
                pieces: 3,
                tier: '2pc',
                text: 'Between Poles · CODA',
              ),
            ],
            descriptionsBySetAndPieces: {
              setBonusDescriptionKey('CODA', 2): kCoda2PcDescription,
            },
          ),
        ),
      ),
    );
    await tester.pump();

    // pieces=3 coverage via key + Text.data (not a second find.text full-line).
    final descFinder =
        find.byKey(const Key('new_ui_set_bonus_desc_set_opt_2pc'));
    expect(descFinder, findsOneWidget);
    expect(tester.widget<Text>(descFinder).data, kCoda2PcDescription);
    expect(find.textContaining('Light Polarity'), findsOneWidget);
  });

  testWidgets('set bonus without description stays name-only (no invented text)',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiSetBonusesPanel(
            active: const [
              MockSetBonus(
                setId: 'set_missing',
                setName: 'Unknown Set',
                pieces: 2,
                tier: '2pc',
                text: 'Unknown Perk · Unknown Set',
              ),
            ],
            // Empty map — no catalog description available.
            descriptionsBySetAndPieces: const {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Unknown Perk · Unknown Set'), findsOneWidget);
    expect(find.text('Unknown Set'), findsOneWidget);
    expect(
      find.byKey(const Key('new_ui_set_bonus_desc_set_missing_2pc')),
      findsNothing,
    );
    // Must not invent perk copy when catalog text is missing.
    expect(find.textContaining('Final blows'), findsNothing);
    expect(find.textContaining('Warmind'), findsNothing);
    expect(find.textContaining('No description'), findsNothing);
    expect(find.textContaining('placeholder'), findsNothing);
  });
}

import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/new_ui/widgets/stat_bar_200.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData(
        brightness: Brightness.dark,
        extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
      ),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(8), child: child),
      ),
    );
  }

  test('formatStatBar200Text covers value/denom only', () {
    expect(formatStatBar200Text(value: 60, target: 200), '60 / 200');
    expect(formatStatBar200Text(value: 100, target: 200), '100 / 200');
    expect(formatStatBar200Text(value: 130, target: 200), '130 / 200');
    expect(formatStatBar200Text(value: 200, target: 200), '200 / 200');
    expect(formatStatBar200Text(value: 130, target: 200), isNot(contains('secondary')));
  });

  test('formatStatBar200Subline is plain Target/tier without jargon', () {
    expect(
      formatStatBar200Subline(value: 100, target: 100),
      'Target 100 · current tier 10',
    );
    expect(formatStatBar200Subline(value: 55), 'Current tier 5');
    expect(formatStatBar200Subline(value: 100, target: 100), isNot(contains('batch')));
    expect(
      formatStatBar200Subline(value: 100, target: 100),
      isNot(contains('start of secondary')),
    );
  });

  test('formatStatBar200Text: no target → / 200; set target → / target', () {
    expect(formatStatBar200Text(value: 70), '70 / 200');
    expect(formatStatBar200Text(value: 90, target: 100), '90 / 100');
    expect(formatStatBar200Text(value: 130, target: 120), '130 / 120');
    expect(formatStatBar200Text(value: 70), isNot(contains('/ 100')));
  });

  test('named enhanced benefits from sandbox curves', () {
    expect(
      formatStatBar200EnhancedBenefits(
        statId: MockStatId.melee,
        value: 130,
      ),
      ['+9% melee ability damage'],
    );
    expect(
      formatStatBar200EnhancedBenefits(
        statId: MockStatId.superAbility,
        value: 110,
      ),
      ['+5% Super ability damage'],
    );
    expect(
      formatStatBar200EnhancedBenefits(
        statId: MockStatId.melee,
        value: 200,
      ),
      ['+30% melee ability damage'],
    );
    // Health exposes every enhanced line (not a collapsed fake name).
    final health = formatStatBar200EnhancedBenefits(
      statId: MockStatId.health,
      value: 200,
    );
    expect(health, hasLength(3));
    expect(health.first, contains('shield capacity'));
    // Negatives: under 100 → no bonus; over 100 → never the word secondary.
    expect(
      formatStatBar200EnhancedBenefits(statId: MockStatId.melee, value: 99),
      isEmpty,
    );
    expect(
      formatStatBar200EnhancedBenefits(statId: MockStatId.melee, value: 130)
          .join(' '),
      isNot(contains('secondary')),
    );
  });

  testWidgets('stat bars render named enhanced benefits only above 100',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(520, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      wrap(
        const Column(
          children: [
            StatBar200(
              label: 'Health',
              value: 60,
              target: 200,
              statId: MockStatId.health,
            ),
            StatBar200(
              label: 'Melee',
              value: 100,
              target: 200,
              statId: MockStatId.melee,
            ),
            StatBar200(
              label: 'Grenade',
              value: 130,
              target: 200,
              statId: MockStatId.grenade,
            ),
            StatBar200(
              label: 'Weapons',
              value: 200,
              target: 200,
              statId: MockStatId.weapons,
            ),
          ],
        ),
      ),
    );

    expect(find.byKey(const Key('stat_bar_200_text_health')), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_text_melee')), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_secondary_health')), findsNothing);
    expect(find.byKey(const Key('stat_bar_200_secondary_melee')), findsNothing);
    expect(find.byKey(const Key('stat_bar_200_secondary_grenade')), findsOneWidget);
    expect(find.textContaining('grenade ability damage'), findsOneWidget);
    expect(find.textContaining('damage vs bosses'), findsWidgets);
    expect(find.text('+30 secondary'), findsNothing);
  });

  testWidgets('no target renders / 200, not / 100', (tester) async {
    await tester.pumpWidget(
      wrap(const StatBar200(label: 'Health', value: 70)),
    );
    expect(find.textContaining('/ 200'), findsOneWidget);
    expect(find.textContaining('/ 100'), findsNothing);
    expect(find.byKey(const Key('stat_bar_200_short_health')), findsNothing);
  });

  testWidgets('target 100 renders / 100; target 120 renders / 120',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        const Column(
          children: [
            StatBar200(
              label: 'Weapons',
              value: 90,
              target: 100,
              statId: MockStatId.weapons,
            ),
            StatBar200(
              label: 'Melee',
              value: 130,
              target: 120,
              statId: MockStatId.melee,
            ),
          ],
        ),
      ),
    );
    expect(find.textContaining('/ 100'), findsOneWidget);
    expect(find.textContaining('/ 120'), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_short_weapons')), findsOneWidget);
    expect(find.text('+9% melee ability damage'), findsOneWidget);
    expect(
      tester.widgetList(find.textContaining('secondary')),
      isEmpty,
    );
  });

  testWidgets('short of target shows short by N', (tester) async {
    await tester.pumpWidget(
      wrap(const StatBar200(label: 'Class', value: 40, target: 55)),
    );
    expect(find.text('short by 15'), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_short_class')), findsOneWidget);
    expect(find.textContaining('/ 55'), findsOneWidget);
  });
}

import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_focus_stat_chip.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_focus_stats.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpChips(
    WidgetTester tester, {
    required List<MockStatTotal> stats,
  }) async {
    final focus = selectNewUiFocusStats(stats);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: Wrap(
            children: [
              for (final s in focus)
                NewUiFocusStatChip(label: s.label, value: s.value),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'chip-order: top 3 by value, tie-break, 4th-highest absent',
    (tester) async {
      await pumpChips(
        tester,
        stats: const [
          MockStatTotal(id: MockStatId.weapons, value: 90),
          MockStatTotal(id: MockStatId.melee, value: 90),
          MockStatTotal(id: MockStatId.grenade, value: 80),
          MockStatTotal(id: MockStatId.superAbility, value: 70),
          MockStatTotal(id: MockStatId.health, value: 60),
          MockStatTotal(id: MockStatId.classAbility, value: 50),
        ],
      );

      expect(find.text('Melee'), findsOneWidget);
      expect(find.text('Weapons'), findsOneWidget);
      expect(find.text('Grenade'), findsOneWidget);
      // Negative: Super is 4th-highest and must not render.
      expect(find.text('Super'), findsNothing);
      expect(find.text('Health'), findsNothing);
      expect(find.text('Class'), findsNothing);

      // Order in the tree: Melee, Weapons, Grenade.
      final melee = tester.getTopLeft(find.text('Melee'));
      final weapons = tester.getTopLeft(find.text('Weapons'));
      final grenade = tester.getTopLeft(find.text('Grenade'));
      expect(melee.dx <= weapons.dx, isTrue);
      expect(weapons.dx <= grenade.dx, isTrue);
    },
  );

  testWidgets(
    '100+ marker: 100 and 130 show; 99 does not',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: const Scaffold(
            body: Wrap(
              children: [
                NewUiFocusStatChip(label: 'Melee', value: 100),
                NewUiFocusStatChip(label: 'Super', value: 130),
                NewUiFocusStatChip(label: 'Grenade', value: 99),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('new_ui_focus_stat_100plus_melee')),
          findsOneWidget);
      expect(find.byKey(const Key('new_ui_focus_stat_100plus_super')),
          findsOneWidget);
      expect(find.byKey(const Key('new_ui_focus_stat_100plus_grenade')),
          findsNothing);
      expect(find.text('100+'), findsNWidgets(2));
    },
  );
}

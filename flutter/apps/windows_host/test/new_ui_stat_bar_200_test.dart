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

  test('formatStatBar200Text covers 60/100/130/200 secondary rules', () {
    expect(formatStatBar200Text(value: 60, target: 200), '60 / 200');
    expect(formatStatBar200Text(value: 100, target: 200), '100 / 200');
    expect(
      formatStatBar200Text(value: 130, target: 200),
      '130 / 200 +30 secondary',
    );
    expect(
      formatStatBar200Text(value: 200, target: 200),
      '200 / 200 +100 secondary',
    );
    // Negative: under 100 never includes secondary text.
    expect(
      formatStatBar200Text(value: 99, target: 200),
      isNot(contains('secondary')),
    );
  });

  test('formatStatBar200Text: no target → / 200; set target → / target', () {
    expect(formatStatBar200Text(value: 70), '70 / 200');
    expect(formatStatBar200Text(value: 90, target: 100), '90 / 100');
    expect(formatStatBar200Text(value: 130, target: 120), '130 / 120 +30 secondary');
    // Negatives for invented default-100 denom.
    expect(formatStatBar200Text(value: 70), isNot(contains('/ 100')));
  });

  testWidgets('stat bars render value/target and secondary only above 100',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      wrap(
        const Column(
          children: [
            StatBar200(label: 'Health', value: 60, target: 200),
            StatBar200(label: 'Melee', value: 100, target: 200),
            StatBar200(label: 'Grenade', value: 130, target: 200),
            StatBar200(label: 'Weapons', value: 200, target: 200),
          ],
        ),
      ),
    );

    expect(find.byKey(const Key('stat_bar_200_text_health')), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_text_melee')), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_text_grenade')), findsOneWidget);
    expect(find.byKey(const Key('stat_bar_200_text_weapons')), findsOneWidget);
    expect(
      find.byKey(const Key('stat_bar_200_secondary_grenade')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('stat_bar_200_secondary_weapons')),
      findsOneWidget,
    );
    expect(find.text('+100 secondary'), findsOneWidget);
    // Negative: value under 100 has no secondary line.
    expect(find.byKey(const Key('stat_bar_200_secondary_health')), findsNothing);
    expect(find.byKey(const Key('stat_bar_200_secondary_melee')), findsNothing);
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
            StatBar200(label: 'Weapons', value: 90, target: 100),
            StatBar200(label: 'Melee', value: 130, target: 120),
          ],
        ),
      ),
    );
    expect(find.textContaining('/ 100'), findsOneWidget);
    expect(find.textContaining('/ 120'), findsOneWidget);
    expect(
      find.byKey(const Key('stat_bar_200_short_weapons')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('stat_bar_200_secondary_melee')),
      findsOneWidget,
    );
    expect(find.text('+30 secondary'), findsOneWidget);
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

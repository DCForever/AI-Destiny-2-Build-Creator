import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_ui_tokens/destiny2_ui_tokens.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_subclass_tab.dart';
import 'package:destiny2_windows_host/new_ui/detail/subclass_plug_presentation.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {double width = 1100}) {
  final base = buildFlapTheme(brightness: Brightness.dark);
  return MaterialApp(
    theme: base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        base.extension<FlapPalette>()!,
        NewUiTokens.dark,
      ],
    ),
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: 900,
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'Subclass tab armor mods grid groups by slot order with empty No mods',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          NewUiSubclassTab(
            subclass: 'Solar',
            abilities: const [
              SubclassPlugPresentation(name: 'Well of Radiance'),
            ],
            aspects: const [
              SubclassPlugPresentation(name: 'Touch of Flame'),
            ],
            fragments: const [
              SubclassPlugPresentation(name: 'Facet of Courage'),
            ],
            rankBySynergy: false,
            onSynergyChanged: (_) {},
            armorModsBySlot: const {
              'helmet': ['Ashes to Assets'],
              'arms': ['Focusing Strike'],
              'chest': <String>[],
              'legs': ['Invigoration'],
              'class_item': ['Powerful Attraction'],
              'general': ['Harmonic Siphon'],
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('new_ui_subclass_armor_mods')), findsOneWidget);

      const order = [
        'helmet',
        'arms',
        'chest',
        'legs',
        'class_item',
        'general',
      ];
      for (final wire in order) {
        expect(
          find.byKey(Key('new_ui_subclass_mod_slot_$wire')),
          findsOneWidget,
        );
      }

      expect(find.text('HELMET'), findsOneWidget);
      expect(find.text('GAUNTLETS'), findsOneWidget);
      expect(find.text('CHEST'), findsOneWidget);
      expect(find.text('LEGS'), findsOneWidget);
      expect(find.text('CLASS ITEM'), findsOneWidget);
      expect(find.text('GENERAL'), findsOneWidget);

      expect(find.textContaining('Ashes to Assets'), findsOneWidget);
      expect(find.text('Focusing Strike'), findsOneWidget);
      expect(find.text('Invigoration'), findsOneWidget);
      expect(find.text('Powerful Attraction'), findsOneWidget);
      expect(find.text('Harmonic Siphon'), findsOneWidget);

      expect(
        find.byKey(const Key('new_ui_subclass_mod_slot_chest_empty')),
        findsOneWidget,
      );
      expect(find.text('No mods'), findsOneWidget);

      // Column order: Helmet → Gauntlets → Chest → Legs → Class Item → General.
      final helmet = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_helmet')),
      );
      final arms = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_arms')),
      );
      final chest = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_chest')),
      );
      final legs = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_legs')),
      );
      final classItem = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_class_item')),
      );
      final general = tester.getTopLeft(
        find.byKey(const Key('new_ui_subclass_mod_slot_general')),
      );
      expect(helmet.dx, lessThan(arms.dx));
      expect(arms.dx, lessThan(chest.dx));
      expect(chest.dx, lessThan(legs.dx));
      expect(legs.dx, lessThan(classItem.dx));
      expect(classItem.dx, lessThan(general.dx));
    },
  );

  testWidgets('General column omitted when unused; empty piece still No mods',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        NewUiSubclassTab(
          subclass: 'Void',
          abilities: const [],
          aspects: const [],
          fragments: const [],
          rankBySynergy: false,
          onSynergyChanged: (_) {},
          armorModsBySlot: const {
            'helmet': ['Ashes to Assets'],
            'arms': <String>[],
            'chest': <String>[],
            'legs': <String>[],
            'class_item': <String>[],
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('new_ui_subclass_mod_slot_general')), findsNothing);
    expect(find.text('GENERAL'), findsNothing);
    expect(
      find.byKey(const Key('new_ui_subclass_mod_helmet_0')),
      findsOneWidget,
    );
    expect(find.text('No mods'), findsNWidgets(4));
  });

  testWidgets('subclass armor mods grid dark golden', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrap(
        NewUiSubclassTab(
          subclass: 'Solar',
          abilities: const [
            SubclassPlugPresentation(name: 'Well of Radiance'),
          ],
          aspects: const [
            SubclassPlugPresentation(name: 'Touch of Flame'),
          ],
          fragments: const [
            SubclassPlugPresentation(name: 'Facet of Courage'),
          ],
          rankBySynergy: false,
          onSynergyChanged: (_) {},
          armorModsBySlot: const {
            'helmet': ['Ashes to Assets'],
            'arms': ['Focusing Strike'],
            'chest': <String>[],
            'legs': ['Invigoration'],
            'class_item': ['Powerful Attraction'],
            'general': ['Harmonic Siphon'],
          },
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byKey(const Key('new_ui_subclass_armor_mods')),
      matchesGoldenFile('goldens/new_ui/subclass_armor_mods_grid_dark.png'),
    );
  });
}

import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_focus_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('selectNewUiFocusStats', () {
    test('returns top 3 by value with deterministic tie-break', () {
      // Weapons 90, Melee 90, Grenade 80, Super 70, Health 60, Class 50.
      // Tie at 90: Melee before Weapons by kMockStatOrder.
      const stats = [
        MockStatTotal(id: MockStatId.weapons, value: 90),
        MockStatTotal(id: MockStatId.melee, value: 90),
        MockStatTotal(id: MockStatId.grenade, value: 80),
        MockStatTotal(id: MockStatId.superAbility, value: 70),
        MockStatTotal(id: MockStatId.health, value: 60),
        MockStatTotal(id: MockStatId.classAbility, value: 50),
      ];
      final focus = selectNewUiFocusStats(stats);
      expect(focus.map((s) => s.id).toList(), [
        MockStatId.melee,
        MockStatId.weapons,
        MockStatId.grenade,
      ]);
      expect(focus.length, 3);
      // Negative: 4th-highest (Super 70) must not appear.
      expect(
        focus.any((s) => s.id == MockStatId.superAbility),
        isFalse,
        reason: '4th-highest Super must be omitted from focus chips',
      );
      expect(
        focus.any((s) => s.id == MockStatId.health),
        isFalse,
      );
    });

    test('returns fewer than 3 when fewer stats exist', () {
      const stats = [
        MockStatTotal(id: MockStatId.grenade, value: 100),
        MockStatTotal(id: MockStatId.health, value: 40),
      ];
      final focus = selectNewUiFocusStats(stats);
      expect(
        [for (final s in focus) s.id],
        [MockStatId.grenade, MockStatId.health],
      );
      expect(focus, hasLength(lessThan(3)));
    });
  });

  group('newUiStatShows100Plus', () {
    test('100 and 130 show marker; 99 does not', () {
      expect(newUiStatShows100Plus(100), isTrue);
      expect(newUiStatShows100Plus(130), isTrue);
      expect(newUiStatShows100Plus(99), isFalse);
      // Negative bound: floor stays false.
      expect(newUiStatShows100Plus(0), isFalse);
    });
  });
}

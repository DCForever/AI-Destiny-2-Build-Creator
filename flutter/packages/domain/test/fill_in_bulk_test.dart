import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('classifyBulkFillInBuild', () {
    FillInSlotMatch held(EquipmentSlot slot) => FillInSlotMatch(
          slot: slot,
          isHeld: true,
          poolHeldCount: 1,
          cap: 2,
          exceedsCap: false,
        );

    FillInSlotMatch missing(EquipmentSlot slot) => FillInSlotMatch(
          slot: slot,
          isHeld: false,
          poolHeldCount: 0,
          cap: 2,
          exceedsCap: false,
        );

    FillInSlotDiff sub(EquipmentSlot slot) => FillInSlotDiff(
          slot: slot,
          currentLabel: '',
          isHeld: false,
          substituteLabel: 'Piece $slot',
          substituteInstanceId: 'i-$slot',
        );

    test('alreadyFilled when every slot is held', () {
      final match = FillInBuildResult(
        buildId: 'b1',
        solipsismFlag: FillInSolipsismFlag.none,
        slots: [held(EquipmentSlot.helmet), held(EquipmentSlot.arms)],
      );
      final row = classifyBulkFillInBuild(
        buildId: 'b1',
        name: 'Build',
        match: match,
        diffs: const [],
      );
      expect(row.outcome, BulkFillInOutcome.alreadyFilled);
      expect(row.slotsFilled, isEmpty);
    });

    test('wouldFill when every empty slot has a substitute', () {
      final match = FillInBuildResult(
        buildId: 'b1',
        solipsismFlag: FillInSolipsismFlag.none,
        slots: [
          held(EquipmentSlot.helmet),
          missing(EquipmentSlot.arms),
          missing(EquipmentSlot.chest),
        ],
      );
      final row = classifyBulkFillInBuild(
        buildId: 'b1',
        name: 'Build',
        match: match,
        diffs: [sub(EquipmentSlot.arms), sub(EquipmentSlot.chest)],
      );
      expect(row.outcome, BulkFillInOutcome.wouldFill);
      expect(row.slotsFilled, [
        EquipmentSlot.arms,
        EquipmentSlot.chest,
      ]);
    });

    test('skipped when any empty slot lacks a substitute', () {
      final match = FillInBuildResult(
        buildId: 'b1',
        solipsismFlag: FillInSolipsismFlag.none,
        slots: [
          missing(EquipmentSlot.helmet),
          missing(EquipmentSlot.special),
        ],
      );
      final row = classifyBulkFillInBuild(
        buildId: 'b1',
        name: 'Build',
        match: match,
        diffs: [sub(EquipmentSlot.helmet)],
      );
      expect(row.outcome, BulkFillInOutcome.skipped);
      expect(row.reason, contains('special'));
      expect(row.slotsFilled, [EquipmentSlot.helmet]);
    });
  });

  group('assembleBulkFillInReport + labels', () {
    test('counts outcomes for frozen id order only', () {
      final rows = {
        'a': const BulkFillInRow(
          buildId: 'a',
          name: 'A',
          outcome: BulkFillInOutcome.wouldFill,
          slotsFilled: [EquipmentSlot.helmet],
        ),
        'b': const BulkFillInRow(
          buildId: 'b',
          name: 'B',
          outcome: BulkFillInOutcome.skipped,
          slotsFilled: [],
          reason: 'incomplete',
        ),
        'c': const BulkFillInRow(
          buildId: 'c',
          name: 'C',
          outcome: BulkFillInOutcome.alreadyFilled,
          slotsFilled: [],
        ),
      };
      final report = assembleBulkFillInReport(
        buildIds: ['a', 'b', 'c'],
        rowsById: rows,
        filtered: true,
      );
      expect(report.scopeTotal, 3);
      expect(report.wouldFill, 1);
      expect(report.skipped, 1);
      expect(report.alreadyFilled, 1);
      expect(report.filtered, isTrue);
      expect(report.rows.map((r) => r.buildId), ['a', 'b', 'c']);
    });

    test('action label switches on filtered flag', () {
      expect(
        bulkFillInActionLabel(visibleCount: 42, filtered: true),
        'Fill In 42 filtered builds',
      );
      expect(
        bulkFillInActionLabel(visibleCount: 42, filtered: false),
        'Fill In all builds',
      );
    });

    test('scope filter detects search and readiness', () {
      expect(
        bulkFillInScopeIsFiltered(query: '', readiness: null),
        isFalse,
      );
      expect(
        bulkFillInScopeIsFiltered(query: 'solar', readiness: null),
        isTrue,
      );
      expect(
        bulkFillInScopeIsFiltered(query: '', readiness: 'empty'),
        isTrue,
      );
    });
  });
}

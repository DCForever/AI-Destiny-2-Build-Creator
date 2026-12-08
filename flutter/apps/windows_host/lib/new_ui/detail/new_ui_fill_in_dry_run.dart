import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../../builds_mock/builds_mock_models.dart';
import 'new_ui_fill_in_drawer.dart';

/// Build dry-run steps from an existing Fill In plan and/or planned diffs.
///
/// Never invents slots — empty inputs yield a single honest "nothing to fill"
/// step from the current build / plan state.
List<NewUiFillInDryRunStep> newUiFillInDryRunSteps({
  required MockBuild build,
  FillInSavedBuildPlan? plan,
  List<FillInSlotDiff> diffs = const [],
  bool rankBySynergy = false,
}) {
  if (diffs.isNotEmpty) {
    return [
      NewUiFillInDryRunStep(
        title: 'Slots',
        why: rankBySynergy
            ? 'Planned from inventory with synergy ranking available.'
            : 'Planned from inventory (today\'s Fill In behavior).',
        items: [
          for (final d in diffs)
            NewUiFillInDryRunItem(
              marker: _markerForDiff(d),
              text: _diffLabel(d),
              detail: (d.note ?? '').trim(),
            ),
        ],
      ),
    ];
  }

  final rows = plan?.rows ?? const <FillInSavedSlotRow>[];
  if (rows.isEmpty) {
    final held = [
      for (final s in build.slots)
        if (s.pieceName.trim().isNotEmpty) s,
    ];
    return [
      NewUiFillInDryRunStep(
        title: 'Sets',
        why: rankBySynergy
            ? 'No Fill In plan yet. Synergy on: Fill In will pick sets that '
                'fit the loop when you Apply.'
            : 'No Fill In plan yet. Synergy off: Fill In needs sets or stat '
                'targets in the link.',
        items: [
          if (held.isEmpty)
            const NewUiFillInDryRunItem(
              marker: NewUiFillInDryRunMarker.skip,
              text: 'Nothing to fill',
            )
          else
            for (final s in held)
              NewUiFillInDryRunItem(
                marker: NewUiFillInDryRunMarker.keep,
                text: '${s.slot}: ${s.pieceName.trim()}',
              ),
        ],
      ),
    ];
  }

  final byState = <String, List<FillInSavedSlotRow>>{};
  for (final r in rows) {
    byState.putIfAbsent(r.state, () => <FillInSavedSlotRow>[]).add(r);
  }

  NewUiFillInDryRunStep stepFor(
    String title,
    String state,
    NewUiFillInDryRunMarker marker,
  ) {
    final list = byState[state] ?? const <FillInSavedSlotRow>[];
    return NewUiFillInDryRunStep(
      title: title,
      items: [
        if (list.isEmpty)
          NewUiFillInDryRunItem(
            marker: NewUiFillInDryRunMarker.skip,
            text: 'No $state rows',
          )
        else
          for (final r in list)
            NewUiFillInDryRunItem(
              marker: marker,
              text: _rowLabel(r),
            ),
      ],
    );
  }

  return [
    stepFor('Keeps', 'held', NewUiFillInDryRunMarker.keep),
    stepFor('Adds', 'filled', NewUiFillInDryRunMarker.add),
    stepFor('Changes', 'proposed', NewUiFillInDryRunMarker.change),
    stepFor('Skips', 'missing', NewUiFillInDryRunMarker.skip),
  ];
}

String _rowLabel(FillInSavedSlotRow r) {
  final name = r.itemName.trim().isNotEmpty
      ? r.itemName.trim()
      : r.slotLabel.trim();
  return '${r.slotWire}: $name';
}

NewUiFillInDryRunMarker _markerForDiff(FillInSlotDiff d) {
  final chosen = (d.substituteLabel ?? '').trim();
  final current = d.currentLabel.trim();
  if (d.isHeld && chosen.isEmpty) return NewUiFillInDryRunMarker.keep;
  if (chosen.isEmpty) return NewUiFillInDryRunMarker.skip;
  if (current.isEmpty) return NewUiFillInDryRunMarker.add;
  if (current == chosen) return NewUiFillInDryRunMarker.keep;
  return NewUiFillInDryRunMarker.change;
}

String _diffLabel(FillInSlotDiff d) {
  final slot = d.slot.wireName;
  final chosen = (d.substituteLabel ?? '').trim();
  final current = d.currentLabel.trim();
  if (d.isHeld && chosen.isEmpty) {
    return current.isEmpty ? '$slot kept' : '$slot · $current';
  }
  if (chosen.isEmpty) return '$slot left as is';
  if (current.isEmpty) return '$slot · $chosen';
  return '$slot: $current → $chosen';
}

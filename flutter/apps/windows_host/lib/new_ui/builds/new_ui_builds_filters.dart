import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_controller.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../theme/new_ui_tokens.dart';

Widget newUiFilterRow({required Widget left, required Widget right}) {
  return Row(
    children: [
      Expanded(child: left),
      const SizedBox(width: NewUiTokens.spaceXs),
      Expanded(child: right),
    ],
  );
}

InputDecoration newUiFilterDecoration(NewUiTokens tokens, String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: tokens.muted, fontSize: 10),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: NewUiTokens.spaceSm,
      vertical: NewUiTokens.spaceXs,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(2),
      borderSide: BorderSide(color: tokens.hairline),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(2),
      borderSide: BorderSide(color: tokens.hairline),
    ),
  );
}

Widget newUiStringFilterDropdown({
  required Key key,
  required String label,
  required String? value,
  required List<String> options,
  required ValueChanged<String?> onChanged,
  required NewUiTokens tokens,
}) {
  return DropdownButtonFormField<String>(
    key: key,
    // ignore: deprecated_member_use
    value: value ?? '',
    isExpanded: true,
    isDense: true,
    dropdownColor: tokens.panelRaised,
    style: TextStyle(color: tokens.foreground, fontSize: 11),
    decoration: newUiFilterDecoration(tokens, label),
    items: [
      const DropdownMenuItem(value: '', child: Text('Any')),
      for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
    ],
    onChanged: onChanged,
  );
}

Widget newUiSetFilterDropdown({
  required BuildsMockController controller,
  required NewUiTokens tokens,
}) {
  return DropdownButtonFormField<String>(
    key: const Key('builds_mock_filter_set'),
    // ignore: deprecated_member_use
    value: controller.filterSetId ?? '',
    isExpanded: true,
    isDense: true,
    dropdownColor: tokens.panelRaised,
    style: TextStyle(color: tokens.foreground, fontSize: 11),
    decoration: newUiFilterDecoration(tokens, 'Set'),
    items: [
      const DropdownMenuItem(value: '', child: Text('Any')),
      for (final s in controller.fixture.sets)
        DropdownMenuItem(value: s.id, child: Text(s.name)),
    ],
    onChanged: controller.setFilterSetId,
  );
}

String newUiReadinessWire(MockReadiness? current) {
  switch (current) {
    case null:
      return '';
    case MockReadiness.ready:
      return 'ready';
    case MockReadiness.notReady:
      return 'not_ready';
    case MockReadiness.filledIn:
      return 'filled_in';
    case MockReadiness.optimized:
      return 'optimized';
  }
}

MockReadiness? newUiReadinessFromWire(String? v) {
  switch (v) {
    case 'ready':
      return MockReadiness.ready;
    case 'not_ready':
      return MockReadiness.notReady;
    case 'filled_in':
      return MockReadiness.filledIn;
    case 'optimized':
      return MockReadiness.optimized;
    default:
      return null;
  }
}

Widget newUiReadinessFilterDropdown({
  required BuildsMockController controller,
  required NewUiTokens tokens,
}) {
  return DropdownButtonFormField<String>(
    key: const Key('builds_mock_filter_readiness'),
    // ignore: deprecated_member_use
    value: newUiReadinessWire(controller.filterReadiness),
    isExpanded: true,
    isDense: true,
    dropdownColor: tokens.panelRaised,
    style: TextStyle(color: tokens.foreground, fontSize: 11),
    decoration: newUiFilterDecoration(tokens, 'Readiness'),
    items: const [
      DropdownMenuItem(value: '', child: Text('Any')),
      DropdownMenuItem(value: 'ready', child: Text('Ready')),
      DropdownMenuItem(value: 'not_ready', child: Text('Not ready')),
      DropdownMenuItem(value: 'filled_in', child: Text('Filled In')),
      DropdownMenuItem(value: 'optimized', child: Text('Optimized')),
    ],
    onChanged: (v) => controller.setFilterReadiness(newUiReadinessFromWire(v)),
  );
}

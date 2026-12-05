import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseSynergyCoverageTable', () {
    test('parses min fixture with BOM stripped', () {
      final bare =
          File('test/fixtures/synergy/coverage_min.csv').readAsStringSync();
      final minResult = parseSynergyCoverageTable('\uFEFF$bare');
      expect(minResult.isOk, isTrue, reason: minResult.detail);
      expect(minResult.isUnavailable, isFalse);
      final table = minResult.table!;
      expect(table.length, 2);
      expect(table.rows.first.itemName, 'Test Finder');
      expect(table.rows.first.itemHash, 111);
      expect(table.rows.first.elements, ['Solar']);
      expect(table.rows.first.resources, ['Orb of Power']);
      expect(table.rows.first.grade, SynergyCoverageGrade.weak);
      expect(table.rows[1].verbs, ['scorch']);
      expect(table.rows[1].grade, SynergyCoverageGrade.strong);
    });

    test('bundled coverage CSV row count matches pin (BOM on disk)', () {
      final bytes = _bundledCoverageBytes();
      expect(bytes.length, greaterThan(3));
      expect(bytes[0], 0xEF);
      expect(bytes[1], 0xBB);
      expect(bytes[2], 0xBF);
      final decoded = utf8.decode(bytes);
      expect(decoded.startsWith('\uFEFF'), isFalse);
      final bundled = parseSynergyCoverageTable('\uFEFF$decoded');
      expect(bundled.isOk, isTrue, reason: bundled.detail);
      expect(bundled.table!.length, kBundledSynergyCoverageRowCount);
      expect(bundled.table!.length, isNot(0));
    });

    test('fails closed on corrupt CSV (unclosed quote)', () {
      final corrupt = parseSynergyCoverageTable('"unterminated');
      expect(corrupt.isOk, isFalse);
      expect(corrupt.table == null && corrupt.isUnavailable, isTrue);
      expect(corrupt.detail, isNot(isEmpty));
    });

    test('fails closed on truncated CSV (wrong width row)', () {
      final header = kSynergyCoverageCsvColumns.join(',');
      final truncated =
          parseSynergyCoverageTable('$header\narmor-mod,only-two\n');
      expect(truncated.isOk, equals(false));
      expect(truncated.table, isNull);
      expect(truncated.detail, contains('fields'));
    });

    test('fails closed on malformed grade', () {
      final header = kSynergyCoverageCsvColumns.join(',');
      final cells = List<String>.filled(kSynergyCoverageCsvColumns.length, 'x');
      cells[0] = 'armor-mod';
      cells[1] = 'Name';
      cells[2] = '1';
      cells[15] = 'mystery';
      final badGrade =
          parseSynergyCoverageTable('$header\n${cells.join(',')}\n');
      expect(badGrade.isOk, isNot(true));
      expect(badGrade.detail, contains('malformed'));
      expect(badGrade.table?.length, isNull);
    });

    test('fails closed on empty input', () {
      final empty = parseSynergyCoverageTable('');
      expect(empty.isUnavailable, isTrue);
      expect(empty.detail, contains('empty'));
      expect(empty.table?.rows, isNull);
    });

    test('fails closed on header-only coverage CSV fixture', () {
      final headerOnlyText = File(
        'test/fixtures/synergy/coverage_header_only.csv',
      ).readAsStringSync();
      final headerOnly = parseSynergyCoverageTable(headerOnlyText);
      expect(headerOnly.isUnavailable, isTrue);
      expect(headerOnly.isOk, isFalse);
      expect(headerOnly.table, isNull);
      expect(headerOnly.detail, contains('no data rows'));
    });
  });

  group('synergy asset sync', () {
    test('windows_host coverage CSV matches docs/synergy canonical', () {
      final docs =
          File(_repoPath('docs/synergy/coverage-table.csv')).readAsBytesSync();
      final asset = File(
        _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
      ).readAsBytesSync();
      expect(docs.length, greaterThan(1000));
      expect(asset.length, docs.length);
      expect(asset, equals(docs));
    });
  });
}

List<int> _bundledCoverageBytes() {
  final docs = File(_repoPath('docs/synergy/coverage-table.csv'));
  final asset = File(
    _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
  );
  expect(docs.lengthSync(), greaterThan(0));
  expect(asset.lengthSync(), docs.lengthSync());
  return asset.readAsBytesSync();
}

String _repoPath(String relative) {
  // dart test cwd = flutter/packages/domain
  return '../../../$relative';
}

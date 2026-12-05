import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseSynergyCoverageTable', () {
    test('parses min fixture with BOM stripped', () {
      final bare =
          File('test/fixtures/synergy/coverage_min.csv').readAsStringSync();
      final result = parseSynergyCoverageTable('\uFEFF$bare');
      expect(result.isOk, isTrue, reason: result.detail);
      expect(result.isUnavailable, isFalse);
      final table = result.table!;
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
      // Dart's utf8.decode strips the BOM; parser still accepts an explicit BOM.
      final decoded = utf8.decode(bytes);
      expect(decoded.startsWith('\uFEFF'), isFalse);
      final result = parseSynergyCoverageTable('\uFEFF$decoded');
      expect(result.isOk, isTrue, reason: result.detail);
      expect(result.table!.length, kBundledSynergyCoverageRowCount);
      expect(result.table!.length, isNot(0));
    });

    test('fails closed on corrupt CSV (unclosed quote)', () {
      final result = parseSynergyCoverageTable('"unterminated');
      expect(result.isOk, isFalse);
      expect(result.table == null && result.isUnavailable, isTrue);
      expect(result.detail, isNot(isEmpty));
    });

    test('fails closed on truncated CSV (wrong width row)', () {
      final header = kSynergyCoverageCsvColumns.join(',');
      final result = parseSynergyCoverageTable('$header\narmor-mod,only-two\n');
      expect(result.isOk, isFalse);
      expect(result.table, isNull);
      expect(result.detail, contains('fields'));
    });

    test('fails closed on malformed grade', () {
      final header = kSynergyCoverageCsvColumns.join(',');
      final cells = List<String>.filled(kSynergyCoverageCsvColumns.length, 'x');
      cells[0] = 'armor-mod';
      cells[1] = 'Name';
      cells[2] = '1';
      cells[15] = 'mystery';
      final result = parseSynergyCoverageTable('$header\n${cells.join(',')}\n');
      expect(result.isOk, isFalse);
      expect(result.detail, contains('malformed'));
      expect(result.table, isNull);
    });

    test('fails closed on empty input', () {
      final result = parseSynergyCoverageTable('');
      expect(result.isOk, isFalse);
      expect(result.detail, contains('empty'));
      expect(result.table, isNull);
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

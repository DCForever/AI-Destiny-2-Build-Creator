import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseSynergyCoverageTable', () {
    test('parses min fixture with BOM stripped', () {
      final bare = File('test/fixtures/synergy/coverage_min.csv').readAsStringSync();
      final withBom = '\uFEFF$bare';
      final result = parseSynergyCoverageTable(withBom);
      expect(result.isUnavailable, isFalse, reason: result.detail);
      expect(result.isOk, isTrue);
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
      final withBom = '\uFEFF$decoded';
      final result = parseSynergyCoverageTable(withBom);
      expect(result.isUnavailable, isFalse, reason: result.detail);
      expect(result.table!.length, kBundledSynergyCoverageRowCount);
      expect(result.table!.length, isNot(0));
    });

    test('fails closed on corrupt CSV (unclosed quote)', () {
      final result = parseSynergyCoverageTable('"unterminated');
      expect(result.isOk, isFalse);
      expect(result.isUnavailable, isTrue);
      expect(result.table, isNull);
    });

    test('fails closed on truncated CSV (header only, wrong width row)', () {
      final header = kSynergyCoverageCsvColumns.join(',');
      final result = parseSynergyCoverageTable('$header\narmor-mod,only-two\n');
      expect(result.isUnavailable, isTrue);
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
      expect(result.isUnavailable, isTrue);
      expect(result.table, isNull);
    });

    test('fails closed on empty input', () {
      final result = parseSynergyCoverageTable('');
      expect(result.isUnavailable, isTrue);
      expect(result.table, isNull);
    });
  });

  group('synergy asset sync', () {
    test('windows_host coverage CSV matches docs/synergy canonical', () {
      final docs = File(_repoPath('docs/synergy/coverage-table.csv')).readAsBytesSync();
      final asset = File(
        _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
      ).readAsBytesSync();
      expect(asset, isNot(equals(<int>[])));
      expect(asset, equals(docs));
    });
  });
}

List<int> _bundledCoverageBytes() {
  final docs = File(_repoPath('docs/synergy/coverage-table.csv'));
  final asset = File(
    _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
  );
  expect(docs.existsSync(), isTrue);
  expect(asset.existsSync(), isTrue);
  return asset.readAsBytesSync();
}

String _repoPath(String relative) {
  // dart test cwd = flutter/packages/domain
  return '../../../$relative';
}

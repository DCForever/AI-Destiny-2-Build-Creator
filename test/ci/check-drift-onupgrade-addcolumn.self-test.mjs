#!/usr/bin/env node
/**
 * Fixtures for drift addColumn / ADD COLUMN lint.
 * Bad pattern: early #118 bare m.addColumn in onUpgrade (022872f6).
 * Bypass forms Skeptic #119 should-fix: tear-off, customStatement, helper.
 * Good: transaction + ensure / if-missing; current main flutter/packages/db.
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
  findBareAddColumns,
  findBareOnUpgradeAddColumns,
  scanDriftOnUpgradeAddColumns,
} from "../../scripts/ci/check-drift-onupgrade-addcolumn-lib.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

const BARE_ONUPGRADE = `
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(builds, builds.origin);
            await m.addColumn(builds, builds.backupId);
            await m.createTable(appMeta);
          }
        },
      );
}
`;

const TX_ONUPGRADE = `
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await transaction(() async {
              await m.addColumn(builds, builds.origin);
            });
          }
        },
      );
}
`;

const IF_MISSING_ONUPGRADE = `
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await _addColumnIfMissing(ex, table: 'builds', column: 'origin', alterSql: '...');
            // equivalent inline guard
            if (!cols.contains('notes')) {
              await m.addColumn(builds, builds.notes);
            }
          }
        },
      );
}
`;

const TEAROFF_BYPASS = `
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            final cols = [builds.origin, builds.notes];
            await Future.forEach(cols, m.addColumn);
          }
        },
      );
}
`;

const CUSTOM_STATEMENT_BYPASS = `
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await customStatement('ALTER TABLE builds ADD COLUMN notes TEXT');
          }
        },
      );
}
`;

const HELPER_BYPASS = `
Future<void> bumpNotes(Migrator m) async {
  await m.addColumn(builds, builds.notes);
}
class AppDatabase extends _$AppDatabase {
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await bumpNotes(m);
          }
        },
      );
}
`;

const MULTILINE_IF_MISSING_OK = `
Future<void> ensureNotes(EnsureUpgradeExecutor ex) async {
  await _addColumnIfMissing(
    ex,
    table: 'builds',
    column: 'notes',
    alterSql: 'ALTER TABLE builds ADD COLUMN notes TEXT',
  );
}
`;

ok("bare m.addColumn in onUpgrade fails", () => {
  const f = findBareOnUpgradeAddColumns(BARE_ONUPGRADE, "fixture.dart");
  if (f.length < 2) throw new Error(JSON.stringify(f));
});

ok("addColumn inside transaction passes", () => {
  const f = findBareOnUpgradeAddColumns(TX_ONUPGRADE, "fixture.dart");
  if (f.length) throw new Error(JSON.stringify(f));
});

ok("if-missing guarded addColumn passes", () => {
  const f = findBareOnUpgradeAddColumns(IF_MISSING_ONUPGRADE, "fixture.dart");
  if (f.length) throw new Error(JSON.stringify(f));
});

ok("tear-off m.addColumn (forEach) fails", () => {
  const f = findBareAddColumns(TEAROFF_BYPASS, "tearoff.dart");
  if (!f.some((x) => /tear-off/i.test(x.detail))) {
    throw new Error(`expected tear-off finding, got ${JSON.stringify(f)}`);
  }
});

ok("customStatement ADD COLUMN fails", () => {
  const f = findBareAddColumns(CUSTOM_STATEMENT_BYPASS, "custom.dart");
  if (!f.some((x) => /customStatement/i.test(x.detail))) {
    throw new Error(`expected customStatement finding, got ${JSON.stringify(f)}`);
  }
});

ok("helper bare addColumn outside onUpgrade fails", () => {
  const f = findBareAddColumns(HELPER_BYPASS, "helper.dart");
  if (!f.some((x) => /addColumn\s*\(/i.test(x.detail))) {
    throw new Error(`expected helper addColumn finding, got ${JSON.stringify(f)}`);
  }
});

ok("multi-line _addColumnIfMissing alterSql passes", () => {
  const f = findBareAddColumns(MULTILINE_IF_MISSING_OK, "ok.dart");
  if (f.length) throw new Error(JSON.stringify(f));
});

ok("current flutter/packages/db on main passes", () => {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");
  const findings = scanDriftOnUpgradeAddColumns({
    roots: [join(repoRoot, "flutter/packages/db")],
    readFile: (p) => readFileSync(p, "utf8"),
  });
  if (findings.length) {
    throw new Error(
      `main db package must pass; got ${JSON.stringify(findings)}`,
    );
  }
});

console.log("check-drift-onupgrade-addcolumn self-test: ok");

#!/usr/bin/env node
/**
 * Fixtures for drift onUpgrade addColumn lint.
 * Bad pattern: early #118 bare m.addColumn in onUpgrade (022872f6).
 * Good: current main flutter/packages/db (transaction + ensure / if-missing).
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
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

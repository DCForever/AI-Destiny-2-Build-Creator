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
  findExecAddColumnCalls,
  isAllowlistedCustomStatementVar,
  isIfMissingGuarded,
  scanDriftOnUpgradeAddColumns,
  stripComments,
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

const CUSTOM_STATEMENT_VAR_BYPASS = `
Future<void> bump(GeneratedDatabase db) async {
  final sql = 'ALTER TABLE builds ADD COLUMN notes TEXT';
  await db.customStatement(sql);
}
`;

const EXEC_ADD_COLUMN_BYPASS = `
Future<void> bumpNotes(EnsureUpgradeExecutor ex) async {
  await ex.exec('ALTER TABLE builds ADD COLUMN notes TEXT');
}
`;

const HAD_COLUMN_GUARDED_OK = `
Future<void> _ensureVariantSubclassKitColumn(EnsureUpgradeExecutor ex) async {
  if (!await ex.tableExists('build_variants')) return;
  final cols = await ex.columnNames('build_variants');
  final hadColumn = cols.contains('subclass_kit');
  if (!hadColumn) {
    await ex.exec(
      "ALTER TABLE build_variants ADD COLUMN subclass_kit TEXT NOT NULL DEFAULT '{}'",
    );
  }
}
`;

const ALLOWLISTED_EXECUTOR_PIPE = `
class DriftEnsureUpgradeExecutor {
  Future<void> exec(String sql) async {
    final parts = sql.split(';').map((s) => s.trim()).where((s) => s.isNotEmpty);
    for (final part in parts) {
      await _db.customStatement(part);
    }
  }
}
`;

ok("customStatement(<non-literal var>) fails", () => {
  const f = findBareAddColumns(CUSTOM_STATEMENT_VAR_BYPASS, "var.dart");
  if (!f.some((x) => /customStatement\(<var:/i.test(x.detail))) {
    throw new Error(`expected customStatement var finding, got ${JSON.stringify(f)}`);
  }
});

ok("exec(... ADD COLUMN ...) unguarded fails", () => {
  const f = findBareAddColumns(EXEC_ADD_COLUMN_BYPASS, "exec.dart");
  if (!f.some((x) => /exec\/execute/i.test(x.detail))) {
    throw new Error(`expected exec ADD COLUMN finding, got ${JSON.stringify(f)}`);
  }
  if (!findExecAddColumnCalls(stripComments(EXEC_ADD_COLUMN_BYPASS)).length) {
    throw new Error("findExecAddColumnCalls missed literal ADD COLUMN");
  }
});

ok("hadColumn + columnNames guarded exec ADD COLUMN passes (no allowlist)", () => {
  const path = "had_column.dart";
  const f = findBareAddColumns(HAD_COLUMN_GUARDED_OK, path);
  if (f.length) {
    throw new Error(`hadColumn guard must pass without allowlist: ${JSON.stringify(f)}`);
  }
  const clean = stripComments(HAD_COLUMN_GUARDED_OK);
  const pos = clean.indexOf("ex.exec");
  if (!isIfMissingGuarded(clean, pos)) {
    throw new Error("expected isIfMissingGuarded for hadColumn pattern");
  }
});

ok("allowlisted ensure_upgrades exec→customStatement(part) passes", () => {
  const path = "flutter/packages/db/lib/src/ensure_upgrades.dart";
  const f = findBareAddColumns(ALLOWLISTED_EXECUTOR_PIPE, path);
  if (f.some((x) => /customStatement\(<var:/i.test(x.detail))) {
    throw new Error(`allowlisted pipe must pass: ${JSON.stringify(f)}`);
  }
  const clean = stripComments(ALLOWLISTED_EXECUTOR_PIPE);
  const pos = clean.indexOf("customStatement(part)");
  if (!isAllowlistedCustomStatementVar(path, clean, pos)) {
    throw new Error("expected allowlist hit for exec→customStatement(part)");
  }
});

ok("non-allowlisted file with customStatement(var) still fails", () => {
  const f = findBareAddColumns(
    ALLOWLISTED_EXECUTOR_PIPE,
    "flutter/packages/db/lib/src/other.dart",
  );
  if (!f.some((x) => /customStatement\(<var:/i.test(x.detail))) {
    throw new Error(
      `allowlist must be path-narrow: ${JSON.stringify(f)}`,
    );
  }
});

const SECOND_EXEC_OUTSIDE_CLASS = `
class DriftEnsureUpgradeExecutor {
  Future<void> exec(String sql) async {
    for (final part in sql.split(';')) {
      await _db.customStatement(part);
    }
  }
}

class RogueHelper {
  Future<void> exec(String sql) async {
    await _db.customStatement(sql);
  }
}
`;

ok("second exec outside DriftEnsureUpgradeExecutor is flagged", () => {
  const path = "flutter/packages/db/lib/src/ensure_upgrades.dart";
  const f = findBareAddColumns(SECOND_EXEC_OUTSIDE_CLASS, path);
  if (!f.some((x) => /customStatement\(<var:\s*sql>/i.test(x.detail))) {
    throw new Error(
      `second exec outside class must flag: ${JSON.stringify(f)}`,
    );
  }
  // DriftEnsureUpgradeExecutor.exec pipe still exempt.
  const partHits = f.filter((x) =>
    /customStatement\(<var:\s*part>/i.test(x.detail),
  );
  if (partHits.length) {
    throw new Error(
      `DriftEnsureUpgradeExecutor.exec must stay allowlisted: ${JSON.stringify(f)}`,
    );
  }
});

const EXEC_VIA_STRING_VAR = `
Future<void> bumpNotes(EnsureUpgradeExecutor ex) async {
  final sql = 'ALTER TABLE builds ADD COLUMN notes TEXT';
  await ex.exec(sql);
}
`;

ok("exec(<var with ADD COLUMN>) unguarded fails", () => {
  const f = findBareAddColumns(EXEC_VIA_STRING_VAR, "exec_var.dart");
  if (!f.some((x) => /exec\/execute\(<var:.*ADD COLUMN/i.test(x.detail))) {
    throw new Error(`expected exec var ADD COLUMN finding, got ${JSON.stringify(f)}`);
  }
});

const CUSTOM_STATEMENT_CALL_BYPASS = `
String buildSql() => 'ALTER TABLE builds ADD COLUMN notes TEXT';
Future<void> bump(GeneratedDatabase db) async {
  await db.customStatement(buildSql());
}
`;

ok("customStatement(<function call>) fails", () => {
  const f = findBareAddColumns(CUSTOM_STATEMENT_CALL_BYPASS, "call.dart");
  if (!f.some((x) => /customStatement\(<call:/i.test(x.detail))) {
    throw new Error(
      `expected customStatement call finding, got ${JSON.stringify(f)}`,
    );
  }
});

ok("guarded exec(<var with ADD COLUMN>) still passes", () => {
  const src = `
Future<void> bump(EnsureUpgradeExecutor ex) async {
  final cols = await ex.columnNames('builds');
  final hadColumn = cols.contains('notes');
  if (!hadColumn) {
    final sql = 'ALTER TABLE builds ADD COLUMN notes TEXT';
    await ex.exec(sql);
  }
}
`;
  const f = findBareAddColumns(src, "guarded_var.dart");
  if (f.length) {
    throw new Error(`guarded exec var must pass: ${JSON.stringify(f)}`);
  }
});

console.log("check-drift-onupgrade-addcolumn self-test: ok");

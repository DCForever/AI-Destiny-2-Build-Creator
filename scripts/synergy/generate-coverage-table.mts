/**
 * Generate docs/synergy/coverage-table.{csv,md} + source-snapshot.json.gz.
 *
 * Default: read committed source-snapshot.json.gz (CI-friendly, no Bungie download).
 * Entity-cache refresh (--from-entities) retired with the Node web app.
 *
 * Usage (repo root):
 *   node --experimental-strip-types scripts/synergy/generate-coverage-table.mts
 *   node --experimental-strip-types scripts/synergy/generate-coverage-table.mts --check
 */
import { readFile, writeFile, mkdir, unlink } from "node:fs/promises";
import { existsSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { gunzipSync, gzipSync } from "node:zlib";

import {
  assertBoltChargeMapsToArc,
  assertCoverageComplete,
  assertScorchMapsToSolar,
  assertVerbsMapCleanly,
  buildSnapshot,
  buildStaticCoverageRows,
  formatStaticCoverageCsv,
  formatStaticCoverageMarkdown,
  summarizeStaticCoverage,
  type StaticCoverageSnapshot,
} from "./lib/staticCoverageTable.ts";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, "../..");
const DOCS_DIR = path.join(REPO_ROOT, "docs/synergy");
const SNAPSHOT_PATH = path.join(DOCS_DIR, "source-snapshot.json.gz");
const LEGACY_SNAPSHOT_PATH = path.join(DOCS_DIR, "source-snapshot.json");
const CSV_PATH = path.join(DOCS_DIR, "coverage-table.csv");
const MD_PATH = path.join(DOCS_DIR, "coverage-table.md");

const args = new Set(process.argv.slice(2));
const checkOnly = args.has("--check");
if (args.has("--from-entities")) {
  console.error(
    "generate-coverage-table: --from-entities retired (Node web entity cache removed).",
  );
  process.exit(2);
}

async function loadSnapshot(): Promise<StaticCoverageSnapshot> {
  const buf = await readFile(SNAPSHOT_PATH);
  return JSON.parse(gunzipSync(buf).toString("utf8")) as StaticCoverageSnapshot;
}

function snapshotEqual(
  a: StaticCoverageSnapshot,
  b: StaticCoverageSnapshot,
): boolean {
  return (
    a.manifestVersion === b.manifestVersion &&
    a.droppedDeprecated === b.droppedDeprecated &&
    a.droppedChampion === b.droppedChampion &&
    JSON.stringify(a.sources) === JSON.stringify(b.sources) &&
    JSON.stringify(a.originTraits) === JSON.stringify(b.originTraits)
  );
}

function normalizeNewlines(text: string): string {
  return text.replace(/\r\n/g, "\n");
}

async function main(): Promise<void> {
  const snapshot = await loadSnapshot();
  const manifestVersion = snapshot.manifestVersion;
  const collected = {
    sources: snapshot.sources,
    originTraits: snapshot.originTraits ?? [],
    droppedDeprecated: snapshot.droppedDeprecated ?? 0,
    droppedChampion: snapshot.droppedChampion ?? 0,
  };

  const rows = buildStaticCoverageRows(
    collected.sources,
    collected.originTraits,
  );
  assertCoverageComplete(collected.sources, rows);
  for (const row of rows) {
    assertVerbsMapCleanly(row.verbs);
  }
  assertBoltChargeMapsToArc(rows);
  assertScorchMapsToSolar(rows);

  const summary = summarizeStaticCoverage(rows, manifestVersion, {
    droppedDeprecated: collected.droppedDeprecated,
    droppedChampion: collected.droppedChampion,
  });
  const csv = formatStaticCoverageCsv(rows);
  const md = formatStaticCoverageMarkdown(rows, summary);
  const nextSnapshot = buildSnapshot(collected, manifestVersion);
  const snapGz = gzipSync(Buffer.from(`${JSON.stringify(nextSnapshot)}\n`, "utf8"), {
    level: 9,
  });

  if (checkOnly) {
    const [existingCsv, existingMd, existingSnapGz] = await Promise.all([
      readFile(CSV_PATH, "utf8"),
      readFile(MD_PATH, "utf8"),
      readFile(SNAPSHOT_PATH),
    ]);
    const existingParsed = JSON.parse(
      gunzipSync(existingSnapGz).toString("utf8"),
    ) as StaticCoverageSnapshot;
    const snapOk = snapshotEqual(existingParsed, nextSnapshot);
    const csvOk = normalizeNewlines(existingCsv) === normalizeNewlines(csv);
    const mdOk = normalizeNewlines(existingMd) === normalizeNewlines(md);
    if (!csvOk || !mdOk || !snapOk) {
      const parts = [
        !csvOk ? "coverage-table.csv" : null,
        !mdOk ? "coverage-table.md" : null,
        !snapOk ? "source-snapshot.json.gz" : null,
      ].filter(Boolean);
      console.error(
        `Synergy coverage stale vs generator: ${parts.join(", ")}. Re-run: node --experimental-strip-types scripts/synergy/generate-coverage-table.mts`,
      );
      process.exit(1);
    }
    console.log(
      `OK: synergy coverage up to date (${summary.totalRows} rows; strong ${summary.perGrade.strong}, weak ${summary.perGrade.weak}, none ${summary.perGrade.none}; dropped deprecated ${summary.droppedDeprecated}, champion ${summary.droppedChampion})`,
    );
    return;
  }

  await mkdir(DOCS_DIR, { recursive: true });
  await writeFile(CSV_PATH, csv, "utf8");
  await writeFile(MD_PATH, md, "utf8");
  await writeFile(SNAPSHOT_PATH, snapGz);
  if (existsSync(LEGACY_SNAPSHOT_PATH)) {
    await unlink(LEGACY_SNAPSHOT_PATH);
  }

  console.log(`Wrote ${CSV_PATH}`);
  console.log(`Wrote ${MD_PATH}`);
  console.log(`Wrote ${SNAPSHOT_PATH}`);
  console.log(
    `Summary: ${summary.totalRows} rows; strong ${summary.perGrade.strong}, weak ${summary.perGrade.weak}, none ${summary.perGrade.none}`,
  );
  console.log(
    `Dropped: deprecated ${summary.droppedDeprecated}, champion ${summary.droppedChampion}`,
  );
  console.log("Per category:", summary.perCategory);
  console.log("Per grade:", summary.perGrade);
  console.log("Per tag column:", summary.perTagColumn);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

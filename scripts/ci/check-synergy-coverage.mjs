#!/usr/bin/env node
/**
 * Fail if docs/synergy coverage outputs are stale vs the generator,
 * if any snapshot source lacks a row, or if matched verbs fail glossary mapping.
 *
 * Runs the Next.js generator in --check mode against committed source-snapshot.json
 * (no Bungie download / no .cache required).
 */
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");
const nextRoot = join(repoRoot, "web/NextJS");
const docsDir = join(repoRoot, "docs/synergy");

const required = [
  "coverage-table.csv",
  "coverage-table.md",
  "source-snapshot.json.gz",
  "README.md",
];

const missing = required.filter((name) => !existsSync(join(docsDir, name)));
if (missing.length > 0) {
  console.error(
    `check-synergy-coverage: missing docs/synergy files: ${missing.join(", ")}`,
  );
  process.exit(1);
}

const result = spawnSync(
  "npx",
  ["tsx", "scripts/synergy/generate-coverage-table.mts", "--check"],
  {
    cwd: nextRoot,
    encoding: "utf8",
    env: process.env,
  },
);

if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);

if (result.status !== 0) {
  process.exit(result.status ?? 1);
}

#!/usr/bin/env node
/**
 * Fail if docs/synergy coverage outputs are stale vs the generator,
 * if any snapshot source lacks a row, or if matched verbs fail glossary mapping.
 *
 * Runs the standalone generator in --check mode against committed
 * source-snapshot.json.gz (no Bungie download / no entity cache required).
 */
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "../..");
const docsDir = join(repoRoot, "docs/synergy");
const generator = join(
  repoRoot,
  "scripts/synergy/generate-coverage-table.mts",
);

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

if (!existsSync(generator)) {
  console.error(`check-synergy-coverage: missing generator at ${generator}`);
  process.exit(1);
}

const result = spawnSync(
  process.execPath,
  ["--experimental-strip-types", generator, "--check"],
  {
    cwd: repoRoot,
    encoding: "utf8",
    env: process.env,
  },
);

if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);

if (result.status !== 0) {
  process.exit(result.status ?? 1);
}

#!/usr/bin/env node
/**
 * CI entry: bare Drift onUpgrade addColumn outside transaction / if-missing.
 * Self-tests: test/ci/check-drift-onupgrade-addcolumn.self-test.mjs
 */
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { scanDriftOnUpgradeAddColumns } from "./check-drift-onupgrade-addcolumn-lib.mjs";

export function main(opts = {}) {
  const repoRoot =
    opts.repoRoot ||
    join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const roots = (opts.roots || ["flutter/packages/db"]).map((r) =>
    join(repoRoot, r),
  );
  const findings = scanDriftOnUpgradeAddColumns({ roots });
  const lines = [
    "## Drift onUpgrade addColumn lint",
    "",
    findings.length
      ? findings
          .map(
            (f) =>
              `- bare \`${f.detail}\` in onUpgrade outside transaction/if-missing: \`${f.path}:${f.line}\``,
          )
          .join("\n")
      : "No bare onUpgrade addColumn outside transaction / if-missing.",
    "",
  ];
  const summary = lines.join("\n");
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, summary, { flag: "a" });
  }
  console.log(summary);
  if (findings.length) {
    console.error("::error::Drift onUpgrade bare addColumn lint failed");
    process.exitCode = 1;
    return findings;
  }
  console.log("drift-onupgrade-addcolumn: ok");
  return findings;
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  main();
}

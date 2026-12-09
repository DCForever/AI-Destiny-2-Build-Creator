#!/usr/bin/env node
/**
 * CI entry: allowlist / workflow edits require risk/ci-runner.
 * Self-tests: test/ci/check-ci-runner-gated-edits.self-test.mjs
 */
import { execSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import {
  analyzeCiRunnerGatedEdits,
  formatCiRunnerGatedSummary,
  resolvePrLabels,
} from "./check-ci-runner-gated-edits-lib.mjs";
import { resolveBase, resolveMergeBase } from "./measure-size-risk-lib.mjs";

export function main(opts = {}) {
  const preferred =
    opts.preferredBase || process.argv[2] || process.env.BASE_REF || "origin/main";
  const sh =
    opts.sh ||
    ((c) =>
      execSync(c, { encoding: "utf8", maxBuffer: 64 * 1024 * 1024 }).trim());
  const preferredResolved = resolveBase(preferred);
  const base = resolveMergeBase(preferredResolved, { sh });
  const nameStatus = sh(`git diff --name-status ${base}...HEAD`);
  // Limit patch to scripts/ci (allowlists) — workflows detected via name-status.
  const paths = [];
  for (const line of nameStatus.split("\n")) {
    if (!line.trim()) continue;
    const parts = line.split("\t");
    for (let i = 1; i < parts.length; i++) {
      if (parts[i].startsWith("scripts/ci/")) paths.push(parts[i]);
    }
  }
  const unique = [...new Set(paths)];
  const patch = unique.length
    ? sh(
        `git diff ${base}...HEAD -- ${unique.map((p) => JSON.stringify(p)).join(" ")}`,
      )
    : "";
  const labels = opts.labels || resolvePrLabels({ sh });
  const result = analyzeCiRunnerGatedEdits({ nameStatus, patch, labels });
  const summary = formatCiRunnerGatedSummary(result);
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, summary, { flag: "a" });
  }
  console.log(summary);
  if (!result.ok) {
    console.error("::error::CI-runner gated edits require risk/ci-runner label");
    if (opts.throwOnFail) {
      const err = new Error("ci-runner-gated-edits: fail");
      err.result = result;
      throw err;
    }
    process.exit(1);
  }
  console.log("ci-runner-gated-edits: ok");
  return result;
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  main();
}

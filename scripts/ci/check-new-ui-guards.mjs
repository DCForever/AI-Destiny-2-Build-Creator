#!/usr/bin/env node
/**
 * New-UI PR guards: boundary allowlist, golden lock, credential path ban.
 * Self-tests: test/ci/check-new-ui-guards.self-test.mjs
 * Piggybacked from measure-size-risk.mjs (no .github edit).
 */
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import {
  findBoundaryViolations,
  findCredentialBanViolations,
  findGoldenLockViolations,
  resolveChangedPaths,
  resolvePrLabels,
  shouldEnforceNewUiGuards,
} from "./check-new-ui-guards-lib.mjs";

export function runNewUiGuards({
  labels,
  entries,
  paths,
  enforce,
} = {}) {
  const resolvedLabels = labels ?? resolvePrLabels();
  const changed =
    entries && paths
      ? { entries, paths }
      : resolveChangedPaths();
  const mustEnforce =
    enforce ?? shouldEnforceNewUiGuards(resolvedLabels, changed.paths);

  const report = {
    enforce: mustEnforce,
    labels: resolvedLabels,
    boundary: [],
    goldenLock: [],
    credentialBan: [],
  };

  if (!mustEnforce) {
    return { ok: true, report, skipped: true };
  }

  report.boundary = findBoundaryViolations(changed.paths);
  report.goldenLock = findGoldenLockViolations(
    changed.entries,
    resolvedLabels,
  );
  report.credentialBan = findCredentialBanViolations(changed.paths);

  const ok =
    report.boundary.length === 0 &&
    report.goldenLock.length === 0 &&
    report.credentialBan.length === 0;
  return { ok, report, skipped: false };
}

export function formatNewUiGuardsSummary(result) {
  const { report, skipped } = result;
  const lines = [
    "## New UI guards",
    "",
    skipped
      ? "_Skipped_ (no `new-ui` label and no `lib/new_ui/` paths)."
      : `_Enforced_ for labels: ${(report.labels || []).join(", ") || "(none)"}`,
    "",
  ];
  if (!skipped) {
    lines.push(
      report.boundary.length
        ? `Boundary violations:\n${report.boundary.map((p) => `- \`${p}\``).join("\n")}`
        : "Boundary: ok",
      "",
      report.goldenLock.length
        ? `Golden lock violations (need \`golden-change\`):\n${report.goldenLock.map((p) => `- \`${p}\``).join("\n")}`
        : "Golden lock: ok",
      "",
      report.credentialBan.length
        ? `Credential ban violations:\n${report.credentialBan.map((p) => `- \`${p}\``).join("\n")}`
        : "Credential ban: ok",
      "",
    );
  }
  return lines.join("\n");
}

/** @returns {void} */
export function main() {
  const result = runNewUiGuards();
  const summary = formatNewUiGuardsSummary(result);
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, summary, { flag: "a" });
  }
  console.log(summary);
  if (!result.ok) {
    console.error("NEW_UI_GUARDS=fail");
    process.exit(1);
  }
  console.log("NEW_UI_GUARDS=ok");
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  main();
}

#!/usr/bin/env node
/**
 * Fixtures for scripts/ci/check-ci-runner-gated-edits-lib.mjs.
 * Reproduces #117 allowlist widening (737b24b7) and ci.yml branch-filter
 * removal (be1d4178): fail without risk/ci-runner, pass with it.
 */
import {
  analyzeCiRunnerGatedEdits,
  findAllowlistAdditions,
  findWorkflowEditPaths,
  hasLabel,
} from "../../scripts/ci/check-ci-runner-gated-edits-lib.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

/** Unified diff shaped like 737b24b7 allowlist widening. */
const ALLOWLIST_WIDEN_DIFF = [
  "diff --git a/scripts/ci/check-new-ui-guards-lib.mjs b/scripts/ci/check-new-ui-guards-lib.mjs",
  "--- a/scripts/ci/check-new-ui-guards-lib.mjs",
  "+++ b/scripts/ci/check-new-ui-guards-lib.mjs",
  "@@ -8,12 +8,27 @@ import { readFileSync } from \"node:fs\";",
  " /** Production files outside new_ui/ that new-ui PRs may change. */",
  " export const NEW_UI_OUTSIDE_ALLOWLIST = [",
  '   "flutter/apps/windows_host/lib/app.dart",',
  '+  "flutter/apps/windows_host/lib/host_bootstrap.dart",',
  '   "flutter/apps/windows_host/lib/settings/settings_page.dart",',
  '   "flutter/apps/windows_host/lib/settings/new_ui_enabled_controller.dart",',
  '   "flutter/apps/windows_host/lib/catalog/catalog_page.dart",',
  '   "flutter/packages/storage/lib/src/storage_root.dart",',
  '   "flutter/packages/storage/lib/src/new_ui_enabled_setting.dart",',
  '   "flutter/packages/storage/lib/destiny2_storage.dart",',
  "+  // Auto-backup builds in app.db (schema + open guard + repos).",
  '+  "flutter/packages/db/lib/destiny2_db.dart",',
  '+  "flutter/packages/db/lib/src/app_database.dart",',
  "+];",
].join("\n");

ok("737b24b7-shaped allowlist widening is detected", () => {
  const adds = findAllowlistAdditions(ALLOWLIST_WIDEN_DIFF);
  if (adds.length < 2) {
    throw new Error(`expected ≥2 allowlist adds, got ${JSON.stringify(adds)}`);
  }
  if (!adds.some((a) => a.line.includes("host_bootstrap.dart"))) {
    throw new Error(JSON.stringify(adds));
  }
  if (!adds.some((a) => a.line.includes("destiny2_db.dart"))) {
    throw new Error(JSON.stringify(adds));
  }
});

ok("be1d4178-shaped workflow edit is detected", () => {
  const paths = findWorkflowEditPaths("M\t.github/workflows/ci.yml");
  if (!paths.includes(".github/workflows/ci.yml")) {
    throw new Error(JSON.stringify(paths));
  }
});

ok("allowlist widen + workflow edit fail without risk/ci-runner", () => {
  const r = analyzeCiRunnerGatedEdits({
    nameStatus: "M\t.github/workflows/ci.yml\nM\tscripts/ci/check-new-ui-guards-lib.mjs",
    patch: ALLOWLIST_WIDEN_DIFF,
    labels: [],
  });
  if (r.ok) throw new Error("expected fail without label");
  if (!r.gated) throw new Error("expected gated");
  if (r.allowlistAdds.length < 1) throw new Error("expected allowlist");
  if (r.workflowPaths.length < 1) throw new Error("expected workflow");
});

ok("same gated edits pass with risk/ci-runner", () => {
  const r = analyzeCiRunnerGatedEdits({
    nameStatus: "M\t.github/workflows/ci.yml\nM\tscripts/ci/check-new-ui-guards-lib.mjs",
    patch: ALLOWLIST_WIDEN_DIFF,
    labels: ["risk/ci-runner", "size/large"],
  });
  if (!r.ok) throw new Error("expected ok with label");
  if (!r.hasCiRunner) throw new Error("hasCiRunner");
});

ok("unrelated scripts/ci edit without allowlist/workflow is ok", () => {
  const r = analyzeCiRunnerGatedEdits({
    nameStatus: "M\tscripts/ci/check-bungie-writes.mjs",
    patch: [
      "diff --git a/scripts/ci/check-bungie-writes.mjs b/scripts/ci/check-bungie-writes.mjs",
      "--- a/scripts/ci/check-bungie-writes.mjs",
      "+++ b/scripts/ci/check-bungie-writes.mjs",
      "@@ -1 +1,2 @@",
      " // header",
      "+const x = 1;",
    ].join("\n"),
    labels: [],
  });
  if (!r.ok) throw new Error(`unexpected fail: ${JSON.stringify(r)}`);
  if (r.gated) throw new Error("should not be gated");
});

ok("hasLabel is case-insensitive", () => {
  if (!hasLabel(["Risk/CI-Runner"], "risk/ci-runner")) {
    throw new Error("case");
  }
});

ok("comment-only allowlist line is not an entry addition", () => {
  const patch = [
    "diff --git a/scripts/ci/check-new-ui-guards-lib.mjs b/scripts/ci/check-new-ui-guards-lib.mjs",
    "--- a/scripts/ci/check-new-ui-guards-lib.mjs",
    "+++ b/scripts/ci/check-new-ui-guards-lib.mjs",
    "@@ -8,3 +8,4 @@",
    " export const NEW_UI_OUTSIDE_ALLOWLIST = [",
    '   "flutter/apps/windows_host/lib/app.dart",',
    "+  // just a comment",
    " ];",
  ].join("\n");
  const adds = findAllowlistAdditions(patch);
  if (adds.length) throw new Error(JSON.stringify(adds));
});

console.log("check-ci-runner-gated-edits self-test: ok");

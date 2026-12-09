/**
 * Shared helpers for new-UI CI guards (boundary / golden lock / credential ban).
 * Invoked from measure-size-risk.mjs (no .github edit).
 */
import { execSync } from "node:child_process";
import { readFileSync } from "node:fs";

/** Production files outside new_ui/ that new-ui PRs may change. */
export const NEW_UI_OUTSIDE_ALLOWLIST = [
  "flutter/apps/windows_host/lib/app.dart",
  "flutter/apps/windows_host/lib/host_bootstrap.dart",
  "flutter/apps/windows_host/lib/settings/settings_page.dart",
  "flutter/apps/windows_host/lib/settings/new_ui_enabled_controller.dart",
  "flutter/apps/windows_host/lib/catalog/catalog_page.dart",
  "flutter/packages/storage/lib/src/storage_root.dart",
  "flutter/packages/storage/lib/src/new_ui_enabled_setting.dart",
  "flutter/packages/storage/lib/destiny2_storage.dart",
  // Auto-backup builds in app.db (schema + open guard + repos).
  "flutter/packages/db/lib/destiny2_db.dart",
  "flutter/packages/db/lib/src/app_database.dart",
  "flutter/packages/db/lib/src/app_database.g.dart",
  "flutter/packages/db/lib/src/ensure_upgrades.dart",
  "flutter/packages/db/lib/src/migration_version_table.dart",
  "flutter/packages/db/lib/src/open_app_database.dart",
  "flutter/packages/db/lib/src/pre_migration_snapshot.dart",
  "flutter/packages/db/lib/src/repos/app_meta_repository.dart",
  "flutter/packages/db/lib/src/repos/auto_backup_repository.dart",
  "flutter/packages/db/lib/src/repos/build_repository.dart",
  "flutter/packages/db/lib/src/repos/library_records.dart",
  "flutter/packages/db/lib/src/schema_notes.dart",
  "flutter/packages/db/lib/src/tables.dart",
];

/** Prefix/glob allow for builds_mock entry files. */
export const NEW_UI_BUILDS_MOCK_ENTRY_RE =
  /^flutter\/apps\/windows_host\/lib\/builds_mock\/builds_mock_page[^/]*\.dart$/;

export const NEW_UI_LIB_PREFIX =
  "flutter/apps/windows_host/lib/new_ui/";

export const GOLDENS_PREFIX =
  "flutter/apps/windows_host/test/goldens/";

export const NEW_UI_GOLDENS_RE =
  /^flutter\/apps\/windows_host\/test\/goldens\/(?:new_ui\/|.*\/new_ui\/)/;

export const CREDENTIAL_BAN_RES = [
  /^flutter\/apps\/windows_host\/lib\/settings\/oauth_account_card\.dart$/,
  /^flutter\/apps\/windows_host\/lib\/auth\//,
  /^flutter\/packages\/bungie\//,
  /credential/i,
];

export function normalizePath(p) {
  return (p || "").replace(/\\/g, "/");
}

export function isAllowedOutsideNewUi(path) {
  const n = normalizePath(path);
  if (NEW_UI_OUTSIDE_ALLOWLIST.includes(n)) return true;
  if (NEW_UI_BUILDS_MOCK_ENTRY_RE.test(n)) return true;
  return false;
}

export function isFlutterProductionPath(path) {
  const n = normalizePath(path);
  if (!n.startsWith("flutter/")) return false;
  if (n.includes("/test/") || n.endsWith("_test.dart")) return false;
  if (!n.endsWith(".dart")) return false;
  if (!n.includes("/lib/")) return false;
  return true;
}

/**
 * Resolve PR labels from env, GitHub event payload, optional gh, or
 * commit-subject marker `[new-ui]` (boundary bootstrap only).
 * `golden-change` is trusted only from real PR labels / PR_LABELS / event /
 * gh — never from a commit subject.
 * @param {{ env?: NodeJS.ProcessEnv, readFile?: typeof readFileSync, sh?: (cmd: string) => string }} [opts]
 */
export function resolvePrLabels(opts = {}) {
  const env = opts.env || process.env;
  const readFile = opts.readFile || readFileSync;
  const sh =
    opts.sh ||
    ((c) =>
      execSync(c, { encoding: "utf8", maxBuffer: 64 * 1024 * 1024 }).trim());
  const labels = new Set();
  if (env.PR_LABELS) {
    for (const s of env.PR_LABELS.split(",")) {
      const t = s.trim();
      if (t) labels.add(t);
    }
  }
  if (env.GITHUB_EVENT_PATH) {
    try {
      const event = JSON.parse(readFile(env.GITHUB_EVENT_PATH, "utf8"));
      const fromEvent =
        event.pull_request?.labels || event.issue?.labels || [];
      for (const l of fromEvent) {
        if (l?.name) labels.add(l.name);
      }
    } catch {
      // fall through
    }
  }
  try {
    const raw = sh(
      `gh pr view --json labels -q '.labels[].name' 2>/dev/null || true`,
    );
    for (const line of raw.split("\n")) {
      const t = line.trim();
      if (t) labels.add(t);
    }
  } catch {
    // gh unavailable
  }
  // `[new-ui]` subject marker bootstraps boundary only — never golden-change.
  try {
    const log = sh("git log --format=%s origin/main..HEAD");
    if (/\[new-ui\]/i.test(log)) labels.add("new-ui");
  } catch {
    // offline / shallow
  }
  return [...labels];
}

export function hasLabel(labels, name) {
  return (labels || []).some((l) => l.toLowerCase() === name.toLowerCase());
}

/**
 * @param {string} nameStatus git diff --name-status output
 * @returns {{ status: string, path: string }[]}
 */
export function parseNameStatus(nameStatus) {
  const out = [];
  for (const line of (nameStatus || "").split("\n")) {
    if (!line.trim()) continue;
    const parts = line.split("\t");
    const status = parts[0] || "";
    // Renames: R100\told\tnew — check both paths.
    if (status.startsWith("R") && parts.length >= 3) {
      out.push({ status, path: normalizePath(parts[1]) });
      out.push({ status, path: normalizePath(parts[2]) });
      continue;
    }
    const path = parts[parts.length - 1];
    if (path) out.push({ status, path: normalizePath(path) });
  }
  return out;
}

export function resolveChangedPaths({
  preferredBase = process.env.BASE_REF || "origin/main",
  sh = (c) =>
    execSync(c, { encoding: "utf8", maxBuffer: 64 * 1024 * 1024 }).trim(),
} = {}) {
  let base;
  try {
    base = sh(`git merge-base HEAD ${preferredBase}`);
  } catch {
    base = preferredBase;
  }
  const nameStatus = sh(`git diff --name-status ${base}...HEAD`);
  const entries = parseNameStatus(nameStatus);
  return {
    base,
    entries,
    paths: [...new Set(entries.map((e) => e.path))],
  };
}

/** Boundary allowlist is new-ui-scoped; golden lock + credential ban always run. */
export function shouldEnforceBoundary(labels, paths) {
  if (hasLabel(labels, "new-ui")) return true;
  return (paths || []).some((p) => normalizePath(p).startsWith(NEW_UI_LIB_PREFIX));
}

/** @deprecated use shouldEnforceBoundary — golden/credential always run. */
export function shouldEnforceNewUiGuards(labels, paths) {
  return shouldEnforceBoundary(labels, paths);
}

export function findBoundaryViolations(paths) {
  const violations = [];
  for (const path of paths) {
    const n = normalizePath(path);
    if (!isFlutterProductionPath(n)) continue;
    if (n.startsWith(NEW_UI_LIB_PREFIX)) continue;
    if (isAllowedOutsideNewUi(n)) continue;
    violations.push(n);
  }
  return violations;
}

export function findGoldenLockViolations(entries, labels) {
  if (hasLabel(labels, "golden-change")) return [];
  const violations = [];
  for (const { status, path } of entries) {
    const n = normalizePath(path);
    if (!n.startsWith(GOLDENS_PREFIX) || !n.endsWith(".png")) continue;
    if (NEW_UI_GOLDENS_RE.test(n) && status.startsWith("A")) continue;
    // Modified or deleted existing goldens need golden-change.
    if (status.startsWith("M") || status.startsWith("D") || status.startsWith("R")) {
      violations.push(`${status}\t${n}`);
    }
  }
  return violations;
}

export function findCredentialBanViolations(paths) {
  const violations = [];
  for (const path of paths) {
    const n = normalizePath(path);
    if (CREDENTIAL_BAN_RES.some((re) => re.test(n))) {
      violations.push(n);
    }
  }
  return violations;
}

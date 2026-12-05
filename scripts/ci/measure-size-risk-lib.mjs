/**
 * Size/risk measurement (production gate logic under scripts/ci/).
 * Self-tests: test/ci/measure-size-risk.self-test.mjs
 */
import { execSync } from "node:child_process";
import { basename } from "node:path";

export const SMALL = 300;

export function resolveBase(preferred) {
  const sh = (c) => execSync(c, { encoding: "utf8" }).trim();
  try {
    sh(`git rev-parse --verify ${preferred}`);
    return preferred;
  } catch {
    throw new Error(
      `Base ref missing or unresolvable: ${preferred} (fail closed; no HEAD~1 fallback)`,
    );
  }
}

/**
 * Gate / CI paths — always set ci-runner; pattern source allowlisted.
 * Includes test/ci/ so gutting detector self-tests still flags review.
 */
export function isCiGatePath(path) {
  if (!path) return false;
  return (
    path.startsWith("scripts/ci/") ||
    path.startsWith(".github/") ||
    path.startsWith("test/ci/")
  );
}

/** @deprecated use isCiGatePath — test/ci/ is now a gate path. */
export function isDetectorSelfTestPath(path) {
  return isCiGatePath(path) && path.startsWith("test/ci/");
}

/**
 * Agent skill docs and markdown prose — never production for size or
 * deletes/dest-write content scans (verification skill text mentions Apply
 * write APIs without shipping write code).
 */
export function isSkillOrMarkdownProsePath(path) {
  if (!path) return false;
  if (/(^|\/)\.cursor\/skills(\/|$)/.test(path)) return true;
  return /\.md$/i.test(path);
}

/** Top-level docs/test + named tests + skill/markdown prose. */
export function isExcludedFromProduction(path) {
  if (!path) return true;
  if (/^docs(\/|$)/.test(path)) return true;
  if (/^docs-site(\/|$)/.test(path)) return true;
  if (/^test(\/|$)/.test(path)) return true;
  if (/^tests(\/|$)/.test(path)) return true;
  if (/(^|\/)__tests__\//.test(path)) return true;
  if (isSkillOrMarkdownProsePath(path)) return true;
  const name = basename(path);
  if (/_test\.(dart|ts|tsx|js|mjs|py|go)$/i.test(name)) return true;
  if (/\.test\.(ts|tsx|js|mjs)$/i.test(name)) return true;
  return false;
}

export function isTestPath(path) {
  if (!path) return false;
  if (isCiGatePath(path)) return false;
  if (/(^|\/)__tests__\//.test(path)) return true;
  if (/(^|\/)test(s)?\//.test(path)) return true;
  if (/_test\.(dart|ts|tsx|js|mjs|py|go)$/i.test(path)) return true;
  if (/\.test\.(ts|tsx|js|mjs)$/i.test(path)) return true;
  return false;
}

/** Keep only +/- body lines; drop context and file headers. */
export function addedOrRemovedBodies(patch) {
  const out = [];
  for (const line of patch.split("\n")) {
    if (line.startsWith("+++") || line.startsWith("---")) continue;
    if (line.startsWith("+") || line.startsWith("-")) out.push(line.slice(1));
  }
  return out.join("\n");
}

/** Keep only added (+) body lines; drop removals, context, and file headers. */
export function addedBodies(patch) {
  const out = [];
  for (const line of patch.split("\n")) {
    if (line.startsWith("+++")) continue;
    if (line.startsWith("+")) out.push(line.slice(1));
  }
  return out.join("\n");
}

/**
 * Drop unified-diff hunks matching [shouldSkip]. Used for CI gate allowlist and
 * skill/markdown prose (never feed deletes/dest-write patterns).
 */
export function stripDiffHunksWhere(patch, shouldSkip) {
  const lines = patch.split("\n");
  const keep = [];
  let skip = false;
  for (const line of lines) {
    const m = line.match(/^diff --git a\/(.+) b\/(.+)$/);
    if (m) {
      skip = shouldSkip(m[1]) || shouldSkip(m[2]);
      if (!skip) keep.push(line);
      continue;
    }
    if (!skip) keep.push(line);
  }
  return keep.join("\n");
}

/**
 * Drop unified-diff hunks for CI gate paths (ci-runner allowlist), including
 * scripts/ci and test/ci detector fixtures.
 */
export function stripCiGateHunks(patch) {
  return stripDiffHunksWhere(
    patch,
    (p) => isCiGatePath(p),
  );
}

/** Drop skill docs + markdown prose hunks from content-flag scans. */
export function stripSkillOrMarkdownHunks(patch) {
  return stripDiffHunksWhere(patch, isSkillOrMarkdownProsePath);
}

/** Windows drive letters for dest-write (quoted, raw, forward/back slash). */
export const DEST_DRIVE_RE = /(?<![A-Za-z])[DdEeZz]:[\\/]/

/** File delete / rename APIs used in this repo. */
export const DELETE_API_RE = /\.(delete|deleteSync|rename|renameSync)\s*\(/;

export function measureSizeRisk(input) {
  let added = 0;
  let deleted = 0;
  const prod = [];
  const gone = [];
  for (const line of input.numstat.split("\n")) {
    if (!line.trim()) continue;
    const [a, d, path] = line.split("\t");
    if (isExcludedFromProduction(path)) continue;
    prod.push(path);
    if (a !== "-") added += Number.parseInt(a, 10) || 0;
    if (d !== "-") deleted += Number.parseInt(d, 10) || 0;
  }
  for (const line of input.nameStatus.split("\n")) {
    if (!line.trim()) continue;
    const [status, ...rest] = line.split("\t");
    const path = rest[rest.length - 1];
    if (!isExcludedFromProduction(path) && status.startsWith("D")) gone.push(path);
  }

  const flags = new Set();
  const allPaths = input.allPaths || prod;
  if (allPaths.some((p) => isCiGatePath(p))) {
    flags.add("ci-runner");
  }
  // Content flags ignore gate detector source (still counted for size +
  // ci-runner) and skill/markdown prose (never production write/delete code).
  const productScan = stripSkillOrMarkdownHunks(
    stripCiGateHunks(input.prodPatch || ""),
  );
  if (
    gone.length ||
    /\b(dismantle|DeleteItem)\b/.test(productScan) ||
    DELETE_API_RE.test(productScan)
  ) {
    flags.add("deletes");
  }
  // Migrations: added AND removed body lines in non-test prod patch (drop
  // context only). Removing a schemaVersion/migration line still flags.
  const productBodies = addedOrRemovedBodies(productScan);
  if (/(migration|schemaVersion|ALTER TABLE)/i.test(productBodies)) {
    flags.add("migrations");
  }
  if (
    /\b(EquipItems?|TransferItem|InsertSocketPlugFree)\b/.test(productScan) ||
    DEST_DRIVE_RE.test(productScan) ||
    /\/Volumes\//.test(productScan)
  ) {
    flags.add("dest-write");
  }
  if (
    /(CLIENT_SECRET|SESSION_SECRET|Bearer\s|refresh[_-]?token|access[_-]?token|token[_-]?store|api[_-]?key)/i.test(
      productScan,
    )
  ) {
    flags.add("auth-secrets");
  }
  if (/(0\.0\.0\.0|HttpServer\.bind|listen\(|HOST\s*=)/i.test(productScan)) {
    flags.add("network-bind");
  }

  const testScan = addedOrRemovedBodies(
    stripSkillOrMarkdownHunks(stripCiGateHunks(input.testPatch || "")),
  );
  const SKIP_WEAK_RE =
    /\bskip\s*:\s*(?:true\b|'[^']*'|"[^"]*")|@Skip\b|\b(?:it|test|describe)\.skip\s*\(/;
  const testDeleted = (input.nameStatus || "")
    .split("\n")
    .some((l) => /^D/.test(l) && isTestPath(l.split("\t").pop()));
  if (
    testDeleted ||
    /findsOneWidget[\s\S]{0,120}findsWidgets/.test(testScan) ||
    /(?:==|equals\s*\(|toEqual\s*\()[\s\S]{0,80}(?:>=|greaterThanOrEqualTo|toBeGreaterThanOrEqual)/.test(
      testScan,
    ) ||
    SKIP_WEAK_RE.test(testScan)
  ) {
    flags.add("test-weakening");
  }

  const size = added <= SMALL ? "Small" : "Large";
  const flagList = [...flags].sort();
  const reviewRequired = size === "Large" || flagList.length > 0;
  return {
    added,
    deleted,
    prod,
    flags: flagList,
    size,
    reviewRequired,
  };
}

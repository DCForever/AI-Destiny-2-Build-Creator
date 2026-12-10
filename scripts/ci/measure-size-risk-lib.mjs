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
 * Diff base for size/risk: merge-base(HEAD, preferred) so stacked /
 * squash-merged history does not count other PRs' lines.
 *
 * @param {string} preferred e.g. origin/main
 * @param {{ sh?: (c: string) => string, head?: string }} [opts]
 */
export function resolveMergeBase(preferred, opts = {}) {
  const sh = opts.sh || ((c) => execSync(c, { encoding: "utf8" }).trim());
  const head = opts.head || "HEAD";
  const base = resolveBase(preferred);
  try {
    return sh(`git merge-base ${head} ${base}`);
  } catch {
    throw new Error(
      `merge-base missing for ${head} and ${base} (fail closed)`,
    );
  }
}

/**
 * Fail closed when merge-base collapses to HEAD while the PR still has a
 * non-empty name-status diff (misconfigured BASE_REF / preferred base).
 * Empty PRs (merge-base == HEAD and empty diff) are allowed.
 *
 * @param {{ mergeBase: string, headSha: string, nameStatus: string }} input
 */
export function refuseIfMergeBaseEqualsHeadUnlessEmpty(input) {
  const mergeBase = String(input.mergeBase || "").trim();
  const headSha = String(input.headSha || "").trim();
  if (!mergeBase || !headSha || mergeBase !== headSha) return;
  const empty = !String(input.nameStatus || "").trim();
  if (empty) return;
  throw new Error(
    `Refusing size/risk measurement: merge-base equals HEAD (${headSha}) ` +
      `but PR diff is not empty. Check BASE_REF / preferred base.`,
  );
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

/** Repo-root `.cursor/skills` only — nested `lib/.cursor/skills/...` is not. */
export function isRootCursorSkillsPath(path) {
  if (!path) return false;
  return /^\.cursor\/skills(\/|$)/.test(path);
}

/**
 * Markdown prose (any path ending in .md, including under .cursor/skills/).
 * Skill scripts (.sh / .mjs / .py / .dart) are not prose.
 */
export function isMarkdownProsePath(path) {
  if (!path) return false;
  return /\.md$/i.test(path);
}

/** @deprecated alias — prose exemption is markdown-only. */
export function isSkillOrMarkdownProsePath(path) {
  return isMarkdownProsePath(path);
}

/**
 * Top-level docs/test + named tests + markdown prose.
 * Skill scripts under `.cursor/skills/**` are production (counted + scanned).
 */
export function isExcludedFromProduction(path) {
  if (!path) return true;
  if (/^docs(\/|$)/.test(path)) return true;
  if (/^docs-site(\/|$)/.test(path)) return true;
  if (/^test(\/|$)/.test(path)) return true;
  if (/^tests(\/|$)/.test(path)) return true;
  if (/(^|\/)__tests__\//.test(path)) return true;
  if (isMarkdownProsePath(path)) return true;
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

/**
 * Extract the finder expression from `expect(FINDER, findsOneWidget|findsWidgets)`.
 * Uses a greedy capture so nested commas inside the finder stay intact.
 * @param {string} line
 * @param {"findsOneWidget"|"findsWidgets"} matcher
 * @returns {string|null}
 */
export function extractExpectFinder(line, matcher) {
  if (!line || (matcher !== "findsOneWidget" && matcher !== "findsWidgets")) {
    return null;
  }
  const re = new RegExp(
    String.raw`\bexpect\s*\(\s*(.+)\s*,\s*${matcher}\s*\)`,
  );
  const m = String(line).match(re);
  if (!m) return null;
  return m[1].replace(/\s+/g, " ").trim();
}

/**
 * True only for a real findsOneWidget → findsWidgets downgrade: the same
 * finder expression appears on a removed (-) line with findsOneWidget and an
 * added (+) line with findsWidgets inside the same unified-diff file hunk.
 * Co-occurrence in a brand-new test file (all + lines) does not qualify.
 *
 * @param {string} patch unified test patch (CI gate hunks already stripped)
 * @returns {boolean}
 */
export function hasSameFinderOneToWidgetsDowngrade(patch) {
  if (!patch) return false;
  let inHunk = false;
  /** @type {string[]} */
  let removed = [];
  /** @type {string[]} */
  let added = [];

  const flush = () => {
    if (!removed.length || !added.length) {
      removed = [];
      added = [];
      return false;
    }
    const oneFinders = new Set();
    for (const line of removed) {
      const f = extractExpectFinder(line, "findsOneWidget");
      if (f) oneFinders.add(f);
    }
    if (!oneFinders.size) {
      removed = [];
      added = [];
      return false;
    }
    for (const line of added) {
      const f = extractExpectFinder(line, "findsWidgets");
      if (f && oneFinders.has(f)) {
        removed = [];
        added = [];
        return true;
      }
    }
    removed = [];
    added = [];
    return false;
  };

  for (const line of patch.split("\n")) {
    if (/^diff --git /.test(line) || line.startsWith("@@")) {
      if (inHunk && flush()) return true;
      inHunk = line.startsWith("@@");
      continue;
    }
    if (!inHunk) continue;
    if (line.startsWith("---") || line.startsWith("+++")) continue;
    if (line.startsWith("-")) removed.push(line.slice(1));
    else if (line.startsWith("+")) added.push(line.slice(1));
  }
  return inHunk && flush();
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
 * Drop unified-diff hunks matching [shouldSkip].
 * When requireBoth is true (markdown prose), skip only if a-path AND b-path
 * match — a rename from lib → skills must still be scanned.
 */
export function stripDiffHunksWhere(patch, shouldSkip, { requireBoth = false } = {}) {
  const lines = patch.split("\n");
  const keep = [];
  let skip = false;
  for (const line of lines) {
    const m = line.match(/^diff --git a\/(.+) b\/(.+)$/);
    if (m) {
      const aSkip = shouldSkip(m[1]);
      const bSkip = shouldSkip(m[2]);
      skip = requireBoth ? aSkip && bSkip : aSkip || bSkip;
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
  return stripDiffHunksWhere(patch, (p) => isCiGatePath(p));
}

/**
 * Drop markdown prose hunks from deletes/dest-write scans only when both
 * a-path and b-path are markdown (rename hole closed).
 */
export function stripMarkdownProseHunks(patch) {
  return stripDiffHunksWhere(patch, isMarkdownProsePath, { requireBoth: true });
}

/** @deprecated use stripMarkdownProseHunks */
export function stripSkillOrMarkdownHunks(patch) {
  return stripMarkdownProseHunks(patch);
}

/** Windows drive letters for dest-write (quoted, raw, forward/back slash). */
export const DEST_DRIVE_RE = /(?<![A-Za-z])[DdEeZz]:[\\/]/

/** File delete / rename APIs used in this repo. */
export const DELETE_API_RE = /\.(delete|deleteSync|rename|renameSync)\s*\(/;

/**
 * Auth/secret content patterns.
 * `token[_-]?store` requires a non-letter boundary so CamelCase type names
 * like MemoryTokenStore do not false-flag skill/README prose.
 */
export const AUTH_SECRETS_RE =
  /CLIENT_SECRET|SESSION_SECRET|Bearer\s|refresh[_-]?token|access[_-]?token|(?<![A-Za-z])token[_-]?store\b|api[_-]?key/i;

/**
 * Parse a git numstat rename path into [oldPath, newPath].
 * Supports `old => new` and brace form `prefix{old => new}suffix`.
 * @returns {[string, string]|null}
 */
export function parseNumstatRenamePath(pathField) {
  if (!pathField) return null;
  const brace = pathField.match(/^(.*)\{(.+?)\s*=>\s*(.+?)\}(.*)$/);
  if (brace) {
    const [, pre, from, to, post] = brace;
    return [`${pre}${from.trim()}${post}`, `${pre}${to.trim()}${post}`];
  }
  const plain = pathField.match(/^(.+?)\s*=>\s*(.+)$/);
  if (plain) return [plain[1].trim(), plain[2].trim()];
  return null;
}

/** Non-md → .md rename/move hides code in prose — treat as a delete. */
export function isNonMarkdownToMarkdownMove(oldPath, newPath) {
  if (!oldPath || !newPath) return false;
  return !isMarkdownProsePath(oldPath) && isMarkdownProsePath(newPath);
}

export function measureSizeRisk(input) {
  let added = 0;
  let deleted = 0;
  const prod = [];
  const gone = [];
  for (const line of input.numstat.split("\n")) {
    if (!line.trim()) continue;
    const [a, d, path] = line.split("\t");
    const rename = parseNumstatRenamePath(path);
    if (rename && isNonMarkdownToMarkdownMove(rename[0], rename[1])) {
      // Moving code into a .md path must still set deletes via gone.
      gone.push(rename[0]);
    }
    if (isExcludedFromProduction(path)) continue;
    // For plain `old => new.md`, path ends in .md so ADDED stays 0; still
    // record the move for review via gone above.
    if (rename) {
      const [, newPath] = rename;
      if (isExcludedFromProduction(newPath)) continue;
    }
    prod.push(path);
    if (a !== "-") added += Number.parseInt(a, 10) || 0;
    if (d !== "-") deleted += Number.parseInt(d, 10) || 0;
  }
  // Non-markdown deletes always set deletes — do not filter through
  // isExcludedFromProduction (skill scripts / docs non-md must still flag).
  // Renames into .md (R###\told\tnew.md) also land in gone.
  for (const line of input.nameStatus.split("\n")) {
    if (!line.trim()) continue;
    const [status, ...rest] = line.split("\t");
    if (status.startsWith("D")) {
      const path = rest[rest.length - 1];
      if (!isMarkdownProsePath(path)) gone.push(path);
      continue;
    }
    if (/^R\d*/.test(status) && rest.length >= 2) {
      const oldPath = rest[0];
      const newPath = rest[rest.length - 1];
      if (isNonMarkdownToMarkdownMove(oldPath, newPath)) {
        gone.push(oldPath);
      }
    }
  }

  const flags = new Set();
  const allPaths = input.allPaths || prod;
  if (allPaths.some((p) => isCiGatePath(p))) {
    flags.add("ci-runner");
  }

  // CI gate sources are allowlisted for content flags (still size + ci-runner).
  const afterCiGate = stripCiGateHunks(input.prodPatch || "");
  // deletes / dest-write ignore markdown prose (both paths must be .md to skip).
  const writeDeleteScan = stripMarkdownProseHunks(afterCiGate);
  // auth-secrets / network-bind / migrations still scan markdown.
  const broadScan = afterCiGate;

  if (
    gone.length ||
    /\b(dismantle|DeleteItem)\b/.test(writeDeleteScan) ||
    DELETE_API_RE.test(writeDeleteScan)
  ) {
    flags.add("deletes");
  }
  // Migrations: added AND removed body lines in non-test prod patch (drop
  // context only). Removing a schemaVersion/migration line still flags.
  const productBodies = addedOrRemovedBodies(broadScan);
  if (/(migration|schemaVersion|ALTER TABLE)/i.test(productBodies)) {
    flags.add("migrations");
  }
  if (
    /\b(EquipItems?|TransferItem|InsertSocketPlugFree)\b/.test(writeDeleteScan) ||
    DEST_DRIVE_RE.test(writeDeleteScan) ||
    /\/Volumes\//.test(writeDeleteScan)
  ) {
    flags.add("dest-write");
  }
  if (AUTH_SECRETS_RE.test(broadScan)) {
    flags.add("auth-secrets");
  }
  if (/(0\.0\.0\.0|HttpServer\.bind|listen\(|HOST\s*=)/i.test(broadScan)) {
    flags.add("network-bind");
  }

  // test-weakening still scans markdown (CI gates only stripped).
  const testPatchStripped = stripCiGateHunks(input.testPatch || "");
  const testScan = addedOrRemovedBodies(testPatchStripped);
  const SKIP_WEAK_RE =
    /\bskip\s*:\s*(?:true\b|'[^']*'|"[^"]*")|@Skip\b|\b(?:it|test|describe)\.skip\s*\(/;
  const testDeleted = (input.nameStatus || "")
    .split("\n")
    .some((l) => /^D/.test(l) && isTestPath(l.split("\t").pop()));
  if (
    testDeleted ||
    hasSameFinderOneToWidgetsDowngrade(testPatchStripped) ||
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

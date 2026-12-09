/**
 * Gate: when measure-size-risk FLAGS include ci-runner, the PR must carry
 * the risk/ci-runner label (Skeptic #117/#118 + #119 YELLOW must-fixes).
 * Allowlist widening detail uses base/head blob compare (not hunk context).
 * Self-tests: test/ci/check-ci-runner-gated-edits.self-test.mjs
 */
import { execSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { isCiGatePath } from "./measure-size-risk-lib.mjs";

/**
 * Const / export array allowlists (name ends with ALLOWLIST).
 * Anchored at line start so prose/comments cannot open a false array.
 */
export const ALLOWLIST_DECL_RE =
  /^\s*(?:export\s+)?const\s+[A-Za-z_][\w]*ALLOWLIST\s*=/;

/** Added line that looks like a new allowlist string entry (diff form). */
export const ALLOWLIST_ENTRY_ADDED_RE =
  /^\+\s*(?:\/\/.*)?["'`][^"'`]+["'`]\s*,?\s*(?:\/\/.*)?$/;

export function normalizePath(p) {
  return (p || "").replace(/\\/g, "/");
}

export function isWorkflowPath(path) {
  return /^\.github\/workflows\//.test(normalizePath(path));
}

export function isScriptsCiPath(path) {
  return /^scripts\/ci\//.test(normalizePath(path));
}

/**
 * Resolve PR labels from env / event / live GitHub API / optional gh.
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
  let prNumber = env.PR_NUMBER || env.GITHUB_PR_NUMBER || "";
  if (env.GITHUB_EVENT_PATH) {
    try {
      const event = JSON.parse(readFile(env.GITHUB_EVENT_PATH, "utf8"));
      const fromEvent =
        event.pull_request?.labels || event.issue?.labels || [];
      for (const l of fromEvent) {
        if (l?.name) labels.add(l.name);
      }
      if (!prNumber) {
        prNumber = String(
          event.pull_request?.number || event.issue?.number || "",
        );
      }
    } catch {
      // fall through
    }
  }
  const repo = env.GITHUB_REPOSITORY;
  if (repo && prNumber && (env.GITHUB_TOKEN || env.GH_TOKEN)) {
    try {
      const raw = sh(
        `curl -sS -H "Authorization: Bearer \${GITHUB_TOKEN:-\$GH_TOKEN}" -H "Accept: application/vnd.github+json" ` +
          `"https://api.github.com/repos/${repo}/issues/${prNumber}/labels"`,
      );
      const arr = JSON.parse(raw);
      if (Array.isArray(arr)) {
        for (const l of arr) {
          if (l?.name) labels.add(l.name);
        }
      }
    } catch {
      // offline / no token
    }
  }
  try {
    const raw = sh(
      `gh pr view ${prNumber || ""} --json labels -q '.labels[].name' 2>/dev/null || true`,
    );
    for (const line of raw.split("\n")) {
      const t = line.trim();
      if (t) labels.add(t);
    }
  } catch {
    // gh unavailable
  }
  return [...labels];
}

export function hasLabel(labels, name) {
  return (labels || []).some((l) => l.toLowerCase() === name.toLowerCase());
}

/**
 * Parse name-status for workflow path edits (reporting detail).
 * @param {string} nameStatus
 * @returns {string[]}
 */
export function findWorkflowEditPaths(nameStatus) {
  const out = [];
  for (const line of (nameStatus || "").split("\n")) {
    if (!line.trim()) continue;
    const parts = line.split("\t");
    const status = parts[0] || "";
    if (status.startsWith("R") && parts.length >= 3) {
      if (isWorkflowPath(parts[1])) out.push(normalizePath(parts[1]));
      if (isWorkflowPath(parts[2])) out.push(normalizePath(parts[2]));
      continue;
    }
    const path = parts[parts.length - 1];
    if (path && isWorkflowPath(path)) out.push(normalizePath(path));
  }
  return [...new Set(out)];
}

function adjustBracketDepth(text, depth) {
  let d = depth;
  for (const ch of text) {
    if (ch === "[") d += 1;
    if (ch === "]") d -= 1;
  }
  return d;
}

/**
 * Extract string entries from every `const …ALLOWLIST = [ … ]` in source.
 * Returns JSON-quoted strings for stable Set compare.
 * @param {string} src
 * @returns {string[]}
 */
export function extractAllowlistEntries(src) {
  const entries = [];
  const lines = (src || "").split("\n");
  let inArray = false;
  let depth = 0;
  let openedThisLine = false;

  for (const line of lines) {
    openedThisLine = false;
    if (!inArray && ALLOWLIST_DECL_RE.test(line)) {
      const openIdx = line.indexOf("[");
      if (openIdx >= 0) {
        inArray = true;
        openedThisLine = true;
        depth = adjustBracketDepth(line.slice(openIdx), 0);
      } else {
        // `const FOO_ALLOWLIST =` then `[` on a later line
        inArray = true;
        depth = 0;
        continue;
      }
    } else if (inArray && depth === 0 && line.includes("[")) {
      openedThisLine = true;
      depth = adjustBracketDepth(line, 0);
    }

    if (inArray) {
      if (/^\s*["'`]/.test(line) && !/^\s*\/\//.test(line)) {
        const m = line.match(/["'`]([^"'`]+)["'`]/);
        if (m) entries.push(JSON.stringify(m[1]));
      }
      if (!openedThisLine) {
        depth = adjustBracketDepth(line, depth);
      }
      if (depth <= 0) inArray = false;
    }
  }
  return entries;
}

/**
 * Compare base vs head source blobs for new ALLOWLIST string entries.
 * Independent of unified-diff context window.
 * @returns {{ path: string, line: string }[]}
 */
export function findAllowlistAdditionsBetween(baseSrc, headSrc, path) {
  const base = new Set(extractAllowlistEntries(baseSrc || ""));
  const findings = [];
  for (const entry of extractAllowlistEntries(headSrc || "")) {
    if (!base.has(entry)) {
      findings.push({ path: normalizePath(path), line: entry });
    }
  }
  return findings;
}

/**
 * Diff-hunk detector (needs declaration in hunk OR -U large context).
 * Prefer findAllowlistAdditionsBetween for CI.
 * @param {string} patch
 * @returns {{ path: string, line: string }[]}
 */
export function findAllowlistAdditions(patch) {
  const findings = [];
  let cur = null;
  let inAllowlistArray = false;
  let bracketDepth = 0;
  let pendingOpen = false;

  const considerAddedEntry = (line) => {
    if (!line.startsWith("+") || line.startsWith("+++")) return;
    if (!inAllowlistArray) return;
    const added = line.slice(1);
    if (!added.trim() || /^\s*\/\//.test(added)) return;
    if (ALLOWLIST_ENTRY_ADDED_RE.test(line)) {
      findings.push({ path: cur, line: added.trim() });
    }
  };

  for (const line of (patch || "").split("\n")) {
    const m = line.match(/^diff --git a\/(.+) b\/(.+)$/);
    if (m) {
      cur = normalizePath(m[2]);
      inAllowlistArray = false;
      bracketDepth = 0;
      pendingOpen = false;
      continue;
    }
    if (line.startsWith("@@")) {
      inAllowlistArray = false;
      bracketDepth = 0;
      pendingOpen = false;
      continue;
    }
    if (!cur || !isScriptsCiPath(cur)) continue;
    if (line.startsWith("---") || line.startsWith("+++")) continue;

    const body =
      line.startsWith("+") || line.startsWith("-") || line.startsWith(" ")
        ? line.slice(1)
        : line;

    if (ALLOWLIST_DECL_RE.test(body)) {
      const openIdx = body.indexOf("[");
      if (openIdx >= 0) {
        inAllowlistArray = true;
        pendingOpen = false;
        bracketDepth = adjustBracketDepth(body.slice(openIdx), 0);
        considerAddedEntry(line);
        if (bracketDepth <= 0) inAllowlistArray = false;
      } else {
        pendingOpen = true;
        inAllowlistArray = false;
        bracketDepth = 0;
      }
      continue;
    }

    if (pendingOpen) {
      const openIdx = body.indexOf("[");
      if (openIdx >= 0) {
        pendingOpen = false;
        inAllowlistArray = true;
        bracketDepth = adjustBracketDepth(body.slice(openIdx), 0);
        considerAddedEntry(line);
        if (bracketDepth <= 0) inAllowlistArray = false;
      }
      continue;
    }

    if (!inAllowlistArray) continue;
    considerAddedEntry(line);
    bracketDepth = adjustBracketDepth(body, bracketDepth);
    if (bracketDepth <= 0) inAllowlistArray = false;
  }
  return findings;
}

/**
 * Build a default-context (3-line) unified diff that appends one entry near
 * the end of a long allowlist — declaration is outside the hunk.
 * Used to prove hunk-only detection fails and blob compare succeeds.
 */
export function buildLongAllowlistAppendDiffOutsideContext() {
  const entries = [];
  for (let i = 0; i < 40; i++) {
    entries.push(`  "flutter/path/file_${String(i).padStart(2, "0")}.dart",`);
  }
  // Default -U3 hunk around the closing of the array: no decl in context.
  return [
    "diff --git a/scripts/ci/check-new-ui-guards-lib.mjs b/scripts/ci/check-new-ui-guards-lib.mjs",
    "--- a/scripts/ci/check-new-ui-guards-lib.mjs",
    "+++ b/scripts/ci/check-new-ui-guards-lib.mjs",
    "@@ -48,3 +48,4 @@",
    ` ${entries[37]}`,
    ` ${entries[38]}`,
    ` ${entries[39]}`,
    '+  "flutter/packages/db/lib/destiny2_db.dart",',
    " ];",
  ].join("\n");
}

export function buildLongAllowlistBaseAndHeadSources() {
  const lines = [
    "export const NEW_UI_OUTSIDE_ALLOWLIST = [",
  ];
  for (let i = 0; i < 40; i++) {
    lines.push(
      `  "flutter/path/file_${String(i).padStart(2, "0")}.dart",`,
    );
  }
  const base = [...lines, "];"].join("\n");
  const head = [
    ...lines,
    '  "flutter/packages/db/lib/destiny2_db.dart",',
    "];",
  ].join("\n");
  return { base, head };
}

/**
 * @param {{
 *   flags?: string[],
 *   allPaths?: string[],
 *   nameStatus?: string,
 *   patch?: string,
 *   allowlistAdds?: { path: string, line: string }[],
 *   labels?: string[],
 * }} input
 */
export function analyzeCiRunnerGatedEdits(input = {}) {
  const labels = input.labels || [];
  const hasCiRunner = hasLabel(labels, "risk/ci-runner");
  let flags = [...(input.flags || [])];
  if (!flags.length && input.allPaths) {
    if (input.allPaths.some((p) => isCiGatePath(p))) {
      flags = ["ci-runner"];
    }
  }
  const gated = flags.includes("ci-runner");
  const workflowPaths = findWorkflowEditPaths(input.nameStatus || "");
  const allowlistAdds =
    input.allowlistAdds ||
    findAllowlistAdditions(input.patch || "");
  return {
    flags,
    workflowPaths,
    allowlistAdds,
    labels,
    hasCiRunner,
    gated,
    ok: !gated || hasCiRunner,
  };
}

export function formatCiRunnerGatedSummary(result) {
  const lines = [
    "## CI-runner gated edits",
    "",
    `Labels: ${(result.labels || []).join(", ") || "(none)"}`,
    `Has \`risk/ci-runner\`: **${result.hasCiRunner ? "yes" : "no"}**`,
    `FLAGS include ci-runner: **${result.gated ? "yes" : "no"}**`,
    "",
  ];
  if (result.workflowPaths.length) {
    lines.push(
      `Workflow edits:\n${result.workflowPaths.map((p) => `- \`${p}\``).join("\n")}`,
      "",
    );
  } else {
    lines.push("Workflow edits: none", "");
  }
  if (result.allowlistAdds.length) {
    lines.push(
      `Allowlist additions (blob compare):\n${result.allowlistAdds
        .map((f) => `- \`${f.path}\`: ${f.line}`)
        .join("\n")}`,
      "",
    );
  } else {
    lines.push("Allowlist additions: none", "");
  }
  if (!result.ok) {
    lines.push(
      "FAIL: measure-size-risk FLAGS include `ci-runner` but PR lacks the `risk/ci-runner` label.",
      "",
    );
  } else if (result.gated) {
    lines.push("OK: ci-runner flag present and `risk/ci-runner` label set.", "");
  } else {
    lines.push("OK: no ci-runner flag.", "");
  }
  return lines.join("\n");
}

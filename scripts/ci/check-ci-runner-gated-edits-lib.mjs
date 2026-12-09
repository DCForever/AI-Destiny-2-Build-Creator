/**
 * Gate: allowlist widening in scripts/ci and .github/workflows edits require
 * the risk/ci-runner PR label (Skeptic findings from auto-backup #117/#118).
 * Self-tests: test/ci/check-ci-runner-gated-edits.self-test.mjs
 */
import { execSync } from "node:child_process";
import { readFileSync } from "node:fs";

/**
 * Const / export array allowlists (name ends with ALLOWLIST).
 * Anchored at line start so prose/comments cannot open a false array.
 * Excludes detector regexes like ALLOWLIST_DECL_RE / ALLOWLIST_ENTRY_ADDED_RE.
 */
export const ALLOWLIST_DECL_RE =
  /^\s*(?:export\s+)?const\s+[A-Za-z_][\w]*ALLOWLIST\s*=/;

/** Added line that looks like a new allowlist string entry. */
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
 * Live API matters: labels added after synchronize are missing from the
 * event payload, and workflows often omit the `labeled` trigger.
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
  // Live label fetch via Actions GITHUB_TOKEN so late-applied risk/ci-runner
  // is visible without waiting for a labeled-event re-run. Token stays in env
  // ($GITHUB_TOKEN); never interpolated into argv/logs from JS.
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
      // offline / no token / no pull-requests:read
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
 * Parse name-status for workflow path edits.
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

/**
 * Detect added allowlist entries in a unified diff of scripts/ci files.
 * Tracks whether the current hunk is inside an *ALLOWLIST* const array.
 * @param {string} patch
 * @returns {{ path: string, line: string }[]}
 */
function adjustBracketDepth(text, depth) {
  let d = depth;
  for (const ch of text) {
    if (ch === "[") d += 1;
    if (ch === "]") d -= 1;
  }
  return d;
}

export function findAllowlistAdditions(patch) {
  const findings = [];
  let cur = null;
  let inAllowlistArray = false;
  let bracketDepth = 0;
  /** Waiting for opening `[` after a real allowlist const assignment. */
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
    if (bracketDepth <= 0) {
      inAllowlistArray = false;
    }
  }
  return findings;
}

/**
 * @param {{ nameStatus?: string, patch?: string, labels?: string[] }} input
 */
export function analyzeCiRunnerGatedEdits(input = {}) {
  const workflowPaths = findWorkflowEditPaths(input.nameStatus || "");
  const allowlistAdds = findAllowlistAdditions(input.patch || "");
  const labels = input.labels || [];
  const hasCiRunner = hasLabel(labels, "risk/ci-runner");
  const gated =
    workflowPaths.length > 0 || allowlistAdds.length > 0;
  return {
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
      `Allowlist additions:\n${result.allowlistAdds
        .map((f) => `- \`${f.path}\`: ${f.line}`)
        .join("\n")}`,
      "",
    );
  } else {
    lines.push("Allowlist additions: none", "");
  }
  if (!result.ok) {
    lines.push(
      "FAIL: allowlist widening and/or `.github/workflows/*` edits require the `risk/ci-runner` label.",
      "",
    );
  } else if (result.gated) {
    lines.push("OK: gated edits present and `risk/ci-runner` label set.", "");
  } else {
    lines.push("OK: no gated edits.", "");
  }
  return lines.join("\n");
}

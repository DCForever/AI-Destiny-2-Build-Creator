/**
 * ProjectTracker ticket gate for feat/fix PRs.
 * Self-tests: test/ci/check-projecttracker-ticket.self-test.mjs
 *
 * A PR is "feature or fix" when its title starts with a feat/fix/bug/feature
 * prefix (conventional, colon-less, or after brackets/emoji) OR it carries a
 * feature/fix/bug/enhancement label (including type/ / kind/ prefixes).
 * Those PRs must cite FEAT-YYYYMMDD-### / BUG-YYYYMMDD-### in the body (outside
 * fences/comments), or a standalone `no-ticket: <reason>` line. Other PRs
 * pass. Fail closed on PR events with a missing/unreadable payload, and when
 * GITHUB_EVENT_NAME is unset/unknown.
 */
import { readFileSync } from "node:fs";

/** Conventional opener: feat|fix|bug|feature with optional scope/breaking. */
export const FEAT_FIX_TITLE_RE =
  /^(feat|fix|bug|feature)(\([^)]*\))?(!)?:\s*/i;

/** Colon-less title starting with the word feat or fix. */
export const FEAT_FIX_WORD_RE = /^(feat|fix)\b/i;

/** Word-bounded ProjectTracker IDs (8-digit date, no internal dashes). */
export const TICKET_ID_RE = /\b(?:FEAT|BUG)-\d{8}-\d{3,}\b/;

/** Exact label names (case-insensitive). */
export const FEATURE_FIX_LABELS = new Set([
  "feature",
  "feat",
  "fix",
  "bug",
  "bugfix",
  "enhancement",
]);

/** Rejected `no-ticket:` placeholder reasons (case-insensitive). */
export const NO_TICKET_PLACEHOLDERS = new Set([
  "none",
  "n/a",
  "na",
  "-",
  "tbd",
]);

/**
 * Known non-PR Actions events that skip the gate. Unset / unknown names fail
 * closed (do not skip).
 */
export const KNOWN_NON_PR_EVENTS = new Set([
  "push",
  "schedule",
  "workflow_dispatch",
  "workflow_call",
  "repository_dispatch",
  "release",
  "create",
  "delete",
  "page_build",
  "deployment",
  "deployment_status",
  "check_run",
  "check_suite",
  "status",
  "gollum",
  "public",
  "fork",
  "watch",
  "star",
  "issues",
  "issue_comment",
  "label",
  "milestone",
  "merge_group",
  "discussion",
  "discussion_comment",
]);

export const FAILURE_HINT =
  "Add a ProjectTracker ticket ID (FEAT-YYYYMMDD-### or BUG-YYYYMMDD-###) " +
  "to the PR body, or a line on its own: no-ticket: <reason>";

/**
 * Drop fenced code (``` / ~~~) and HTML comments so ticket / no-ticket
 * markers inside them do not count.
 * @param {string} body
 */
export function stripIgnoredBodyRegions(body) {
  let s = String(body || "");
  s = s.replace(/<!--[\s\S]*?-->/g, "\n");
  s = s.replace(/```[\s\S]*?```/g, "\n");
  s = s.replace(/~~~[\s\S]*?~~~/g, "\n");
  // Unclosed fence: strip through EOF so a hidden ID cannot pass.
  s = s.replace(/```[\s\S]*$/g, "\n");
  s = s.replace(/~~~[\s\S]*$/g, "\n");
  return s;
}

/**
 * Strip leading emoji/symbol runs (keep letters, digits, `[`).
 * @param {string} s
 */
export function stripLeadingDecorations(s) {
  return String(s || "").replace(/^(?:[^\p{L}\p{N}\[]+\s*)+/u, "");
}

/**
 * @param {string} title
 * @returns {boolean}
 */
export function titleIsFeatOrFix(title) {
  let t = stripLeadingDecorations(String(title || "").trim());
  // `[fix] …` / `[feat] …` counts even when the bracket is the prefix.
  if (/^\[(feat|fix|bug|feature)\]/i.test(t)) return true;
  // Drop other leading tags like [WIP], then any leftover decorations.
  while (/^\[[^\]]*\]\s*/.test(t)) {
    t = t.replace(/^\[[^\]]*\]\s*/, "");
    t = stripLeadingDecorations(t);
  }
  if (FEAT_FIX_TITLE_RE.test(t)) return true;
  if (FEAT_FIX_WORD_RE.test(t)) return true;
  return false;
}

/**
 * Exact names plus `prefix/name` where name is a feat/fix key
 * (type/bug, kind/feature, a/b/enhancement).
 * @param {string[]|undefined} labels
 */
export function labelsMarkFeatOrFix(labels) {
  for (const raw of labels || []) {
    const name = String(raw || "")
      .trim()
      .toLowerCase();
    if (!name) continue;
    if (FEATURE_FIX_LABELS.has(name)) return true;
    const parts = name.split("/").filter(Boolean);
    if (parts.length >= 2 && FEATURE_FIX_LABELS.has(parts[parts.length - 1])) {
      return true;
    }
  }
  return false;
}

/**
 * @param {{ title?: string, labels?: string[] }} input
 */
export function isFeatureOrFixPr(input = {}) {
  return titleIsFeatOrFix(input.title) || labelsMarkFeatOrFix(input.labels);
}

/**
 * True when stripped body has a valid FEAT-/BUG- ticket ID.
 * @param {string} body
 */
export function bodyHasTicketId(body) {
  return TICKET_ID_RE.test(stripIgnoredBodyRegions(body));
}

/**
 * @param {string} reason
 */
export function isPlaceholderNoTicketReason(reason) {
  return NO_TICKET_PLACEHOLDERS.has(String(reason || "").trim().toLowerCase());
}

/**
 * Find a standalone `no-ticket: <reason>` line after stripping fences/comments.
 * Empty or placeholder reasons are not valid.
 * @param {string} body
 * @returns {{
 *   found: boolean,
 *   reason: string|null,
 *   emptyReason: boolean,
 *   placeholderReason: boolean,
 * }}
 */
export function findNoTicketMarker(body) {
  const lines = stripIgnoredBodyRegions(body).split(/\r?\n/);
  let emptyReason = false;
  let placeholderReason = false;
  for (const line of lines) {
    const trimmed = line.trim();
    const m = trimmed.match(/^no-ticket:\s*(.*)$/i);
    if (!m) continue;
    const reason = String(m[1] || "").trim();
    if (!reason) {
      emptyReason = true;
      continue;
    }
    if (isPlaceholderNoTicketReason(reason)) {
      placeholderReason = true;
      continue;
    }
    return {
      found: true,
      reason,
      emptyReason: false,
      placeholderReason: false,
    };
  }
  return { found: false, reason: null, emptyReason, placeholderReason };
}

/**
 * Pure check against already-parsed PR fields.
 * @param {{ title?: string, body?: string, labels?: string[] }} input
 */
export function checkProjectTrackerTicket(input = {}) {
  const title = String(input.title || "");
  const body = String(input.body || "");
  const labels = input.labels || [];
  const required = isFeatureOrFixPr({ title, labels });
  if (!required) {
    return {
      ok: true,
      skipped: false,
      required: false,
      ticketId: null,
      noTicketReason: null,
      message:
        "OK: PR is not feat/fix (title/labels); ProjectTracker ticket not required",
    };
  }

  const visible = stripIgnoredBodyRegions(body);
  const ticketMatch = visible.match(TICKET_ID_RE);
  if (ticketMatch) {
    return {
      ok: true,
      skipped: false,
      required: true,
      ticketId: ticketMatch[0],
      noTicketReason: null,
      message: `OK: found ProjectTracker ticket ${ticketMatch[0]}`,
    };
  }

  const marker = findNoTicketMarker(body);
  if (marker.found) {
    return {
      ok: true,
      skipped: false,
      required: true,
      ticketId: null,
      noTicketReason: marker.reason,
      message: `OK: no-ticket exemption with reason: ${marker.reason}`,
    };
  }

  let detail =
    "no FEAT-/BUG- ticket ID and no valid `no-ticket: <reason>` line";
  if (marker.emptyReason) {
    detail = "found `no-ticket:` with an empty reason";
  } else if (marker.placeholderReason) {
    detail = "found `no-ticket:` with a placeholder reason";
  }
  return {
    ok: false,
    skipped: false,
    required: true,
    ticketId: null,
    noTicketReason: null,
    message: `FAIL: feat/fix PR requires a ProjectTracker ticket (${detail}). ${FAILURE_HINT}`,
  };
}

/**
 * @param {object} event
 * @returns {{ title: string, body: string, labels: string[] }|null}
 */
export function extractPrFields(event) {
  const pr = event?.pull_request;
  if (!pr || typeof pr !== "object") return null;
  const labels = [];
  for (const l of pr.labels || []) {
    if (l?.name) labels.push(String(l.name));
  }
  return {
    title: String(pr.title || ""),
    body: String(pr.body || ""),
    labels,
  };
}

/**
 * Load PR context from Actions env. Known non-PR events skip. Unset or
 * unknown event names fail closed. PR events fail closed when the payload
 * path is missing, unreadable, or has no PR object.
 *
 * @param {{
 *   env?: NodeJS.ProcessEnv,
 *   readFile?: typeof readFileSync,
 * }} [opts]
 */
export function loadPrContextFromEnv(opts = {}) {
  const env = opts.env || process.env;
  const readFile = opts.readFile || readFileSync;
  const eventName = String(env.GITHUB_EVENT_NAME || "").trim();

  if (!eventName) {
    throw new Error(
      "GITHUB_EVENT_NAME is unset (fail closed). " + FAILURE_HINT,
    );
  }

  const isPrEvent =
    eventName === "pull_request" || eventName === "pull_request_target";

  if (!isPrEvent) {
    if (KNOWN_NON_PR_EVENTS.has(eventName)) {
      return {
        skip: true,
        skipMessage: `Skipping ProjectTracker ticket check on non-PR event (${eventName})`,
      };
    }
    throw new Error(
      `Unknown GITHUB_EVENT_NAME "${eventName}" (fail closed; skip only known non-PR events). ${FAILURE_HINT}`,
    );
  }

  const eventPath = env.GITHUB_EVENT_PATH;
  if (!eventPath) {
    throw new Error(
      "GITHUB_EVENT_PATH is missing on a pull_request event (fail closed). " +
        FAILURE_HINT,
    );
  }

  let event;
  try {
    event = JSON.parse(readFile(eventPath, "utf8"));
  } catch (err) {
    throw new Error(
      `GITHUB_EVENT_PATH is unreadable (${eventPath}): ${
        err instanceof Error ? err.message : String(err)
      } (fail closed). ${FAILURE_HINT}`,
    );
  }

  const fields = extractPrFields(event);
  if (!fields) {
    throw new Error(
      "GitHub event payload has no pull_request object (fail closed). " +
        FAILURE_HINT,
    );
  }
  return { skip: false, ...fields };
}

/**
 * @param {ReturnType<typeof checkProjectTrackerTicket> & { skip?: boolean, skipMessage?: string }} result
 */
export function formatProjectTrackerSummary(result) {
  const lines = ["## ProjectTracker ticket", ""];
  if (result.skip) {
    lines.push(result.skipMessage || "Skipped", "");
    return lines.join("\n");
  }
  lines.push(`Required: **${result.required ? "yes" : "no"}**`);
  if (result.ticketId) lines.push(`Ticket: \`${result.ticketId}\``);
  if (result.noTicketReason) {
    lines.push(`no-ticket reason: ${result.noTicketReason}`);
  }
  lines.push("", result.message, "");
  return lines.join("\n");
}

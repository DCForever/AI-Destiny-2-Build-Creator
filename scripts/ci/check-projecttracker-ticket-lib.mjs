/**
 * ProjectTracker ticket gate for feat/fix PRs.
 * Self-tests: test/ci/check-projecttracker-ticket.self-test.mjs
 *
 * A PR is "feature or fix" when its title starts with a conventional
 * feat/fix prefix OR it carries a feature/fix/bug label. Those PRs must
 * cite FEAT-YYYYMMDD-### / BUG-YYYYMMDD-### in the body, or a standalone
 * `no-ticket: <reason>` line. Other PRs pass. Fail closed on PR events
 * with a missing/unreadable payload.
 */
import { readFileSync } from "node:fs";

/** Conventional commit feat/fix opener (scope + breaking optional). */
export const FEAT_FIX_TITLE_RE =
  /^(feat|fix)(\([^)]*\))?(!)?:\s*/i;

/** Word-bounded ProjectTracker IDs (8-digit date, no internal dashes). */
export const TICKET_ID_RE = /\b(?:FEAT|BUG)-\d{8}-\d{3,}\b/;

/** Labels that mark a PR as feature/fix (case-insensitive exact). */
export const FEATURE_FIX_LABELS = new Set([
  "feature",
  "feat",
  "fix",
  "bug",
  "bugfix",
]);

export const FAILURE_HINT =
  "Add a ProjectTracker ticket ID (FEAT-YYYYMMDD-### or BUG-YYYYMMDD-###) " +
  "to the PR body, or a line on its own: no-ticket: <reason>";

/**
 * @param {string} title
 * @returns {boolean}
 */
export function titleIsFeatOrFix(title) {
  return FEAT_FIX_TITLE_RE.test(String(title || "").trim());
}

/**
 * @param {string[]|undefined} labels
 * @returns {boolean}
 */
export function labelsMarkFeatOrFix(labels) {
  for (const raw of labels || []) {
    const name = String(raw || "")
      .trim()
      .toLowerCase();
    if (FEATURE_FIX_LABELS.has(name)) return true;
  }
  return false;
}

/**
 * @param {{ title?: string, labels?: string[] }} input
 * @returns {boolean}
 */
export function isFeatureOrFixPr(input = {}) {
  return titleIsFeatOrFix(input.title) || labelsMarkFeatOrFix(input.labels);
}

/**
 * True when body has a valid FEAT-/BUG- ticket ID.
 * @param {string} body
 */
export function bodyHasTicketId(body) {
  return TICKET_ID_RE.test(String(body || ""));
}

/**
 * Find a standalone `no-ticket: <reason>` line (trimmed per line).
 * Empty reason after the colon is not valid.
 * @param {string} body
 * @returns {{ found: boolean, reason: string|null, emptyReason: boolean }}
 */
export function findNoTicketMarker(body) {
  const lines = String(body || "").split(/\r?\n/);
  let emptyReason = false;
  for (const line of lines) {
    const trimmed = line.trim();
    const m = trimmed.match(/^no-ticket:\s*(.*)$/i);
    if (!m) continue;
    const reason = String(m[1] || "").trim();
    if (!reason) {
      emptyReason = true;
      continue;
    }
    return { found: true, reason, emptyReason: false };
  }
  return { found: false, reason: null, emptyReason };
}

/**
 * Pure check against already-parsed PR fields.
 * @param {{ title?: string, body?: string, labels?: string[] }} input
 * @returns {{
 *   ok: boolean,
 *   skipped: boolean,
 *   required: boolean,
 *   ticketId: string|null,
 *   noTicketReason: string|null,
 *   message: string,
 * }}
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
      message: "OK: PR is not feat/fix (title/labels); ProjectTracker ticket not required",
    };
  }

  const ticketMatch = body.match(TICKET_ID_RE);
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

  const detail = marker.emptyReason
    ? "found `no-ticket:` with an empty reason"
    : "no FEAT-/BUG- ticket ID and no valid `no-ticket: <reason>` line";
  return {
    ok: false,
    skipped: false,
    required: true,
    ticketId: null,
    noTicketReason: null,
    message:
      `FAIL: feat/fix PR requires a ProjectTracker ticket (${detail}). ${FAILURE_HINT}`,
  };
}

/**
 * Read title/labels/body from a GitHub event payload object.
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
 * Load PR context from Actions env. Non-PR events skip. PR events fail
 * closed when the payload path is missing, unreadable, or has no PR object.
 *
 * @param {{
 *   env?: NodeJS.ProcessEnv,
 *   readFile?: typeof readFileSync,
 * }} [opts]
 * @returns {{
 *   skip: boolean,
 *   skipMessage?: string,
 *   title?: string,
 *   body?: string,
 *   labels?: string[],
 * }}
 */
export function loadPrContextFromEnv(opts = {}) {
  const env = opts.env || process.env;
  const readFile = opts.readFile || readFileSync;
  const eventName = String(env.GITHUB_EVENT_NAME || "").trim();
  const isPrEvent =
    eventName === "pull_request" || eventName === "pull_request_target";

  if (!isPrEvent) {
    return {
      skip: true,
      skipMessage: `Skipping ProjectTracker ticket check on non-PR event (${eventName || "unset"})`,
    };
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
 * Format a short step summary.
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

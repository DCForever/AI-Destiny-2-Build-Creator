#!/usr/bin/env node
/**
 * Fixtures for scripts/ci/check-projecttracker-ticket*.mjs
 *
 * Original brief cases 1–7 + label bug, plus Skeptic YELLOW widening:
 * fences/comments, enhancement/type labels, feature:/bug:/colon-less,
 * unset event fail-closed, placeholder no-ticket reasons, bracket/emoji titles.
 */
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  bodyHasTicketId,
  checkProjectTrackerTicket,
  findNoTicketMarker,
  isFeatureOrFixPr,
  labelsMarkFeatOrFix,
  loadPrContextFromEnv,
  stripIgnoredBodyRegions,
  titleIsFeatOrFix,
} from "../../scripts/ci/check-projecttracker-ticket-lib.mjs";
import { main as ticketMain } from "../../scripts/ci/check-projecttracker-ticket.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

function expectFail(result, hint) {
  if (result.ok) throw new Error(`expected FAIL: ${hint || JSON.stringify(result)}`);
}

function expectPass(result, hint) {
  if (!result.ok) {
    throw new Error(`expected PASS (${hint || ""}): ${result.message}`);
  }
}

ok("1. feat title, no ID, no marker -> FAIL", () => {
  const r = checkProjectTrackerTicket({
    title: "feat: add inventory filter",
    body: "Implements the filter UI.",
    labels: [],
  });
  expectFail(r);
  if (!/ProjectTracker ticket/i.test(r.message)) {
    throw new Error(`message missing hint: ${r.message}`);
  }
});

ok("2a. feat title with FEAT-20261210-001 -> PASS", () => {
  const r = checkProjectTrackerTicket({
    title: "feat(scope): inventory filter",
    body: "Tracks FEAT-20261210-001 in ProjectTracker.",
    labels: [],
  });
  expectPass(r);
  if (r.ticketId !== "FEAT-20261210-001") {
    throw new Error(`ticketId=${r.ticketId}`);
  }
});

ok("2b. fix title with BUG-20261210-042 -> PASS", () => {
  const r = checkProjectTrackerTicket({
    title: "fix!: crash on empty set",
    body: "Fixes BUG-20261210-042",
    labels: [],
  });
  expectPass(r);
  if (r.ticketId !== "BUG-20261210-042") {
    throw new Error(`ticketId=${r.ticketId}`);
  }
});

ok("3. malformed ID FEAT-2026-12-10-001 only -> FAIL", () => {
  if (bodyHasTicketId("See FEAT-2026-12-10-001")) {
    throw new Error("dashed date must not match TICKET_ID_RE");
  }
  const r = checkProjectTrackerTicket({
    title: "feat: something",
    body: "Ticket FEAT-2026-12-10-001 is malformed.",
    labels: [],
  });
  expectFail(r);
});

ok("4. no-ticket: with empty reason -> FAIL", () => {
  const marker = findNoTicketMarker("no-ticket:\n");
  if (marker.found || !marker.emptyReason) {
    throw new Error(JSON.stringify(marker));
  }
  const r = checkProjectTrackerTicket({
    title: "feat: docs tweak",
    body: "no-ticket:\n",
    labels: [],
  });
  expectFail(r);
  if (!/empty reason/i.test(r.message)) {
    throw new Error(r.message);
  }
});

ok("5. no-ticket: docs-only follow-up -> PASS", () => {
  const r = checkProjectTrackerTicket({
    title: "feat: changelog typo",
    body: "no-ticket: docs-only follow-up\n",
    labels: [],
  });
  expectPass(r);
  if (r.noTicketReason !== "docs-only follow-up") {
    throw new Error(JSON.stringify(r));
  }
});

ok("6. non-feat/fix PR (chore:) -> PASS", () => {
  const r = checkProjectTrackerTicket({
    title: "chore: bump CI pin",
    body: "No product change.",
    labels: [],
  });
  expectPass(r);
  if (r.required) throw new Error("chore should not require ticket");
});

ok("7. missing payload on a PR run -> FAIL", () => {
  let threw = false;
  let message = "";
  try {
    loadPrContextFromEnv({
      env: { GITHUB_EVENT_NAME: "pull_request" },
    });
  } catch (err) {
    threw = true;
    message = err instanceof Error ? err.message : String(err);
  }
  if (!threw) throw new Error("expected fail closed without GITHUB_EVENT_PATH");
  if (!/GITHUB_EVENT_PATH is missing/i.test(message)) {
    throw new Error(message);
  }

  try {
    ticketMain({
      env: { GITHUB_EVENT_NAME: "pull_request" },
      throwOnFail: true,
    });
    throw new Error("main should have thrown");
  } catch (err) {
    if (!String(err.message || err).includes("GITHUB_EVENT_PATH")) {
      throw err;
    }
  }
});

ok("label-based: title Update X, label bug, no ID -> FAIL", () => {
  if (!labelsMarkFeatOrFix(["Bug"])) {
    throw new Error("Bug label should mark feat/fix");
  }
  const r = checkProjectTrackerTicket({
    title: "Update X",
    body: "Quick patch.",
    labels: ["bug"],
  });
  expectFail(r);
});

ok("push event skips", () => {
  const ctx = loadPrContextFromEnv({
    env: { GITHUB_EVENT_NAME: "push" },
  });
  if (!ctx.skip) throw new Error("expected skip on push");
  const result = ticketMain({
    env: { GITHUB_EVENT_NAME: "push" },
    throwOnFail: true,
  });
  if (!result.skipped) throw new Error(JSON.stringify(result));
});

ok("readable event payload supplies title/body/labels", () => {
  const dir = mkdtempSync(join(tmpdir(), "pt-ticket-"));
  const eventPath = join(dir, "event.json");
  writeFileSync(
    eventPath,
    JSON.stringify({
      pull_request: {
        title: "feat: from event",
        body: "Refs FEAT-20261210-001",
        labels: [{ name: "size/small" }],
      },
    }),
  );
  try {
    const ctx = loadPrContextFromEnv({
      env: {
        GITHUB_EVENT_NAME: "pull_request",
        GITHUB_EVENT_PATH: eventPath,
      },
    });
    if (ctx.skip) throw new Error("should not skip");
    if (ctx.title !== "feat: from event") throw new Error(ctx.title);
    if (!ctx.body.includes("FEAT-20261210-001")) throw new Error(ctx.body);
    const r = ticketMain({
      env: {
        GITHUB_EVENT_NAME: "pull_request",
        GITHUB_EVENT_PATH: eventPath,
      },
      throwOnFail: true,
    });
    expectPass(r);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

ok("unreadable event path fails closed on PR", () => {
  let threw = false;
  try {
    loadPrContextFromEnv({
      env: {
        GITHUB_EVENT_NAME: "pull_request",
        GITHUB_EVENT_PATH: "/tmp/does-not-exist-projecttracker-event.json",
      },
    });
  } catch (err) {
    threw = true;
    if (!String(err.message || err).includes("unreadable")) {
      throw new Error(String(err));
    }
  }
  if (!threw) throw new Error("expected unreadable fail");
});

ok("event without pull_request object fails closed", () => {
  const dir = mkdtempSync(join(tmpdir(), "pt-ticket-nopr-"));
  const eventPath = join(dir, "event.json");
  writeFileSync(eventPath, JSON.stringify({ ref: "refs/heads/main" }));
  try {
    let threw = false;
    try {
      loadPrContextFromEnv({
        env: {
          GITHUB_EVENT_NAME: "pull_request",
          GITHUB_EVENT_PATH: eventPath,
        },
      });
    } catch (err) {
      threw = true;
      if (!/no pull_request object/i.test(String(err.message || err))) {
        throw err;
      }
    }
    if (!threw) throw new Error("expected missing pull_request fail");
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

ok("title helpers cover scope and breaking forms", () => {
  for (const t of [
    "feat: x",
    "FIX(scope): y",
    "feat!: z",
    "fix(ui)!: a",
  ]) {
    if (!titleIsFeatOrFix(t)) throw new Error(t);
  }
  if (isFeatureOrFixPr({ title: "docs: x", labels: ["feat"] }) !== true) {
    throw new Error("feat label should require ticket");
  }
});

ok("whitespace-only no-ticket reason fails", () => {
  const r = checkProjectTrackerTicket({
    title: "feat: x",
    body: "no-ticket:   \t  ",
    labels: [],
  });
  expectFail(r);
});

// --- Skeptic YELLOW: fences / HTML comments ---

ok("ticket ID only inside ``` fence does not pass", () => {
  const body = [
    "Looks documented.",
    "```",
    "FEAT-20261210-001",
    "```",
    "No real ticket outside.",
  ].join("\n");
  if (bodyHasTicketId(body)) throw new Error("fenced ID must not count");
  if (TICKET_VISIBLE(body)) throw new Error("strip failed");
  const r = checkProjectTrackerTicket({
    title: "feat: fenced only",
    body,
    labels: [],
  });
  expectFail(r);
});

ok("ticket ID only inside ~~~ fence does not pass", () => {
  const body = "~~~\nBUG-20261210-099\n~~~\n";
  if (bodyHasTicketId(body)) throw new Error("tilde-fenced ID must not count");
  const r = checkProjectTrackerTicket({
    title: "fix: tilde fence",
    body,
    labels: [],
  });
  expectFail(r);
});

ok("ticket ID only inside HTML comment does not pass", () => {
  const body = "Intro.\n<!-- FEAT-20261210-001 -->\nOutro.";
  if (bodyHasTicketId(body)) throw new Error("comment ID must not count");
  const r = checkProjectTrackerTicket({
    title: "feat: comment only",
    body,
    labels: [],
  });
  expectFail(r);
});

ok("no-ticket line only inside fence does not pass", () => {
  const body = ["```", "no-ticket: hidden in fence", "```", ""].join("\n");
  const marker = findNoTicketMarker(body);
  if (marker.found) throw new Error("fenced no-ticket must not count");
  const r = checkProjectTrackerTicket({
    title: "feat: fenced exemption",
    body,
    labels: [],
  });
  expectFail(r);
});

ok("no-ticket line only inside HTML comment does not pass", () => {
  const body = "<!--\nno-ticket: hidden in comment\n-->\n";
  const marker = findNoTicketMarker(body);
  if (marker.found) throw new Error("comment no-ticket must not count");
  const r = checkProjectTrackerTicket({
    title: "feat: comment exemption",
    body,
    labels: [],
  });
  expectFail(r);
});

ok("ticket ID outside fence still passes when fence also has text", () => {
  const body = [
    "Refs FEAT-20261210-001",
    "```",
    "example FEAT-20990101-999",
    "```",
  ].join("\n");
  const r = checkProjectTrackerTicket({
    title: "feat: real + fenced",
    body,
    labels: [],
  });
  expectPass(r);
  if (r.ticketId !== "FEAT-20261210-001") throw new Error(r.ticketId);
});

// --- Skeptic YELLOW: widened labels ---

ok("label enhancement requires ticket", () => {
  if (!labelsMarkFeatOrFix(["enhancement"])) {
    throw new Error("enhancement label");
  }
  const r = checkProjectTrackerTicket({
    title: "Update docs chrome",
    body: "Polish only.",
    labels: ["enhancement"],
  });
  expectFail(r);
});

ok("label type/bug requires ticket", () => {
  if (!labelsMarkFeatOrFix(["type/bug"])) throw new Error("type/bug");
  const r = checkProjectTrackerTicket({
    title: "Update X",
    body: "no id",
    labels: ["type/bug"],
  });
  expectFail(r);
});

ok("label kind/feature requires ticket", () => {
  if (!labelsMarkFeatOrFix(["kind/feature"])) throw new Error("kind/feature");
  const r = checkProjectTrackerTicket({
    title: "More buttons",
    body: "no id",
    labels: ["kind/feature"],
  });
  expectFail(r);
});

ok("label type/feat and kind/fix and a/b/enhancement require ticket", () => {
  for (const label of ["type/feat", "kind/fix", "team/a/enhancement"]) {
    if (!labelsMarkFeatOrFix([label])) throw new Error(label);
  }
});

// --- Skeptic YELLOW: widened titles ---

ok("title feature: requires ticket", () => {
  if (!titleIsFeatOrFix("feature: not only conventional")) {
    throw new Error("feature: should count");
  }
  const r = checkProjectTrackerTicket({
    title: "feature: inventory filter",
    body: "No ticket yet.",
    labels: [],
  });
  expectFail(r);
});

ok("title bug: requires ticket", () => {
  if (!titleIsFeatOrFix("bug: crash")) throw new Error("bug:");
  const r = checkProjectTrackerTicket({
    title: "bug: null deref",
    body: "needs id",
    labels: [],
  });
  expectFail(r);
});

ok("colon-less title Fix the thing requires ticket", () => {
  if (!titleIsFeatOrFix("Fix the thing")) throw new Error("Fix the thing");
  if (!titleIsFeatOrFix("feat something new")) throw new Error("feat word");
  const r = checkProjectTrackerTicket({
    title: "Fix the thing",
    body: "still no ticket",
    labels: [],
  });
  expectFail(r);
});

ok("bracket prefix [fix] requires ticket", () => {
  if (!titleIsFeatOrFix("[fix] crash on empty set")) {
    throw new Error("[fix]");
  }
  const r = checkProjectTrackerTicket({
    title: "[Fix] crash on empty set",
    body: "no id",
    labels: [],
  });
  expectFail(r);
});

ok("emoji before fix: requires ticket", () => {
  if (!titleIsFeatOrFix("🐛 fix: null guard")) {
    throw new Error("emoji fix:");
  }
  const r = checkProjectTrackerTicket({
    title: "🐛 fix: null guard",
    body: "no id",
    labels: [],
  });
  expectFail(r);
});

ok("[WIP] feat: still requires ticket after tag strip", () => {
  if (!titleIsFeatOrFix("[WIP] feat: behind tag")) {
    throw new Error("[WIP] feat:");
  }
});

// --- Skeptic YELLOW: unset / unknown event ---

ok("unset GITHUB_EVENT_NAME fails closed", () => {
  let threw = false;
  let message = "";
  try {
    loadPrContextFromEnv({ env: {} });
  } catch (err) {
    threw = true;
    message = err instanceof Error ? err.message : String(err);
  }
  if (!threw) throw new Error("expected fail on unset event name");
  if (!/GITHUB_EVENT_NAME is unset/i.test(message)) {
    throw new Error(message);
  }
});

ok("unknown GITHUB_EVENT_NAME fails closed", () => {
  let threw = false;
  try {
    loadPrContextFromEnv({ env: { GITHUB_EVENT_NAME: "mystery_event" } });
  } catch (err) {
    threw = true;
    if (!/Unknown GITHUB_EVENT_NAME/i.test(String(err.message || err))) {
      throw err;
    }
  }
  if (!threw) throw new Error("expected fail on unknown event");
});

// --- Skeptic YELLOW: placeholder no-ticket reasons ---

ok("no-ticket placeholder reasons fail", () => {
  for (const reason of ["none", "n/a", "na", "-", "tbd", "N/A", "TBD"]) {
    const r = checkProjectTrackerTicket({
      title: "feat: placeholder",
      body: `no-ticket: ${reason}\n`,
      labels: [],
    });
    expectFail(r, reason);
    if (!/placeholder reason/i.test(r.message)) {
      throw new Error(`${reason}: ${r.message}`);
    }
  }
});

console.log("check-projecttracker-ticket self-test: ok");

/** Helper: visible body still has a ticket ID after strip (for fence tests). */
function TICKET_VISIBLE(body) {
  return /\b(?:FEAT|BUG)-\d{8}-\d{3,}\b/.test(stripIgnoredBodyRegions(body));
}

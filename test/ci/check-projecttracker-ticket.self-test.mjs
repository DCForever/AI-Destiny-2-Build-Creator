#!/usr/bin/env node
/**
 * Fixtures for scripts/ci/check-projecttracker-ticket*.mjs
 *
 * Cases from the ProjectTracker CI gate brief:
 * 1. feat title, no ID, no marker -> FAIL
 * 2. feat + FEAT- ID / fix + BUG- ID -> PASS
 * 3. malformed FEAT-2026-12-10-001 only -> FAIL
 * 4. no-ticket: with empty reason -> FAIL
 * 5. no-ticket: docs-only follow-up -> PASS
 * 6. chore: title, no labels -> PASS
 * 7. missing payload on PR run -> FAIL
 * Plus: title Update X, label bug, no ID -> FAIL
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

  // main() also exits/throws fail-closed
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
  if (titleIsFeatOrFix("feature: not conventional")) {
    throw new Error("feature: alone is not a conventional prefix");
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

console.log("check-projecttracker-ticket self-test: ok");

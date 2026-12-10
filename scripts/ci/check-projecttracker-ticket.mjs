#!/usr/bin/env node
/**
 * CI entry: require ProjectTracker ticket on feat/fix PRs.
 * Reads title/labels/body from $GITHUB_EVENT_PATH only (no ${{ }}
 * interpolation of PR text into the workflow run: line).
 * Self-tests: test/ci/check-projecttracker-ticket.self-test.mjs
 */
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import {
  checkProjectTrackerTicket,
  formatProjectTrackerSummary,
  loadPrContextFromEnv,
} from "./check-projecttracker-ticket-lib.mjs";

export function main(opts = {}) {
  const load = opts.loadPrContext || loadPrContextFromEnv;
  let context;
  try {
    context = load({ env: opts.env, readFile: opts.readFile });
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error(`::error::${message}`);
    if (opts.throwOnFail) {
      const e = new Error(message);
      e.code = "projecttracker-ticket-fail-closed";
      throw e;
    }
    process.exit(1);
  }

  if (context.skip) {
    const summary = formatProjectTrackerSummary({
      skip: true,
      skipMessage: context.skipMessage,
    });
    if (process.env.GITHUB_STEP_SUMMARY) {
      writeFileSync(process.env.GITHUB_STEP_SUMMARY, summary, { flag: "a" });
    }
    console.log(summary);
    console.log("projecttracker-ticket: skipped");
    return { ok: true, skipped: true, message: context.skipMessage };
  }

  const result = checkProjectTrackerTicket({
    title: context.title,
    body: context.body,
    labels: context.labels,
  });
  const summary = formatProjectTrackerSummary(result);
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, summary, { flag: "a" });
  }
  console.log(summary);
  if (!result.ok) {
    console.error(`::error::${result.message}`);
    if (opts.throwOnFail) {
      const e = new Error(result.message);
      e.result = result;
      throw e;
    }
    process.exit(1);
  }
  console.log("projecttracker-ticket: ok");
  return result;
}

const isMain =
  process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  main();
}

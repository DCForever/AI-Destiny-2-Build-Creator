#!/usr/bin/env node
/**
 * Keep DEBUG.md aligned with Flutter-only operator verification.
 * Anti-regression: Node web /debug tree must stay gone.
 * Self-tests: test/ci/check-debug-docs.self-test.mjs
 */
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const DEBUG_MD = "DEBUG.md";
const FORBIDDEN_NEXT_DEBUG = "web/NextJS/src/app/debug";
const REQUIRED_MD_MARKERS = [
  "Flutter",
  "windows_host",
  "verify-destiny-flutter",
];

/**
 * @param {string} debugMdText
 * @param {string} marker
 * @returns {boolean}
 */
export function debugMdMentionsMarker(debugMdText, marker) {
  return debugMdText.includes(marker);
}

/**
 * Fail closed if a retired Node web debug tree is reintroduced.
 * @param {string} repoRoot
 * @returns {boolean}
 */
export function hasForbiddenNextDebugTree(repoRoot) {
  return existsSync(join(repoRoot, FORBIDDEN_NEXT_DEBUG));
}

/**
 * @param {string} repoRoot
 * @returns {{ findings: string[], ok: boolean }}
 */
export function checkDebugDocs(repoRoot) {
  const findings = [];
  const debugMdPath = join(repoRoot, DEBUG_MD);

  if (!existsSync(debugMdPath)) {
    findings.push(`missing \`${DEBUG_MD}\``);
  }

  if (hasForbiddenNextDebugTree(repoRoot)) {
    findings.push(
      `forbidden retired path \`${FORBIDDEN_NEXT_DEBUG}\` (Node web app removed)`,
    );
  }

  const md = existsSync(debugMdPath) ? readFileSync(debugMdPath, "utf8") : "";
  for (const marker of REQUIRED_MD_MARKERS) {
    if (!debugMdMentionsMarker(md, marker)) {
      findings.push(
        `DEBUG.md missing required Flutter verification marker \`${marker}\``,
      );
    }
  }

  if (/web\/NextJS/i.test(md) || /docs-site/i.test(md)) {
    findings.push(
      "DEBUG.md must not reference `web/NextJS` or `docs-site` (Flutter-only)",
    );
  }

  return { findings, ok: findings.length === 0 };
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const { findings } = checkDebugDocs(repoRoot);
  const text = [
    "## Debug docs scan",
    "",
    findings.length
      ? findings.map((f) => `- ${f}`).join("\n")
      : "DEBUG.md documents Flutter verification; Node web /debug tree absent.",
    "",
  ].join("\n");
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, text, { flag: "a" });
  }
  console.log(text);
  if (findings.length) {
    console.error("::error::Debug docs scan failed");
    process.exit(1);
  }
  console.log("debug-docs: ok");
}

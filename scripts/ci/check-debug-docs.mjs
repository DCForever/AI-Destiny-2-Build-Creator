#!/usr/bin/env node
/**
 * Keep DEBUG.md route inventory + production 404 gate in sync with code.
 * Self-tests: test/ci/check-debug-docs.self-test.mjs
 */
import { existsSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const DEBUG_MD = "DEBUG.md";
const DEBUG_APP = "web/NextJS/src/app/debug";
const LAYOUT = "web/NextJS/src/app/debug/layout.tsx";

/**
 * @param {string} debugAppDir
 * @returns {string[]} route names (directory under debug/)
 */
export function listDebugRoutes(debugAppDir) {
  if (!existsSync(debugAppDir)) return [];
  return readdirSync(debugAppDir, { withFileTypes: true })
    .filter((d) => d.isDirectory())
    .map((d) => d.name)
    .filter((name) => existsSync(join(debugAppDir, name, "page.tsx")))
    .sort();
}

/**
 * @param {string} debugMdText
 * @param {string} route
 * @returns {boolean}
 */
export function debugMdMentionsRoute(debugMdText, route) {
  const needle = `/debug/${route}`;
  return debugMdText.includes(needle);
}

/**
 * Production must 404 /debug/* — gate lives in DebugLayout.
 * @param {string} layoutText
 * @returns {boolean}
 */
export function layoutHasProductionNotFound(layoutText) {
  return (
    /NODE_ENV\s*===\s*["']production["']/.test(layoutText) &&
    /\bnotFound\s*\(/.test(layoutText)
  );
}

/**
 * @param {string} repoRoot
 * @returns {{ findings: string[], routes: string[], ok: boolean }}
 */
export function checkDebugDocs(repoRoot) {
  const findings = [];
  const debugMdPath = join(repoRoot, DEBUG_MD);
  const debugAppDir = join(repoRoot, DEBUG_APP);
  const layoutPath = join(repoRoot, LAYOUT);

  if (!existsSync(debugMdPath)) {
    findings.push(`missing \`${DEBUG_MD}\``);
  }
  if (!existsSync(debugAppDir)) {
    findings.push(`missing \`${DEBUG_APP}\``);
  }
  if (!existsSync(layoutPath)) {
    findings.push(`missing \`${LAYOUT}\``);
  }

  const routes = existsSync(debugAppDir) ? listDebugRoutes(debugAppDir) : [];
  if (existsSync(debugAppDir) && routes.length === 0) {
    findings.push(`no debug page.tsx routes under \`${DEBUG_APP}\``);
  }

  const md = existsSync(debugMdPath) ? readFileSync(debugMdPath, "utf8") : "";
  for (const route of routes) {
    if (!debugMdMentionsRoute(md, route)) {
      findings.push(
        `DEBUG.md missing route \`/debug/${route}\` (page at ${DEBUG_APP}/${route}/page.tsx)`,
      );
    }
  }

  if (existsSync(layoutPath)) {
    const layoutText = readFileSync(layoutPath, "utf8");
    if (!layoutHasProductionNotFound(layoutText)) {
      findings.push(
        `${LAYOUT} must call notFound() when NODE_ENV === "production"`,
      );
    }
  }

  return { findings, routes, ok: findings.length === 0 };
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const { findings, routes } = checkDebugDocs(repoRoot);
  const text = [
    "## Debug docs scan",
    "",
    `Found **${routes.length}** debug routes: ${routes.map((r) => `\`/debug/${r}\``).join(", ") || "(none)"}`,
    "",
    findings.length
      ? findings.map((f) => `- ${f}`).join("\n")
      : "DEBUG.md mentions every debug route; production notFound gate present.",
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

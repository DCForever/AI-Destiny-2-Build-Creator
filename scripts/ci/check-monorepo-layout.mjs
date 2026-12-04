#!/usr/bin/env node
/**
 * Enforce monorepo nest layout (Next under web/NextJS, Dart under flutter/).
 * Self-tests: test/ci/check-monorepo-layout.self-test.mjs
 */
import { existsSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const FORBIDDEN_ROOT_DIRS = ["src", "packages", "apps"];
const REQUIRED_PATHS = [
  "web/NextJS/package.json",
  "web/NextJS/src/app",
  "flutter/pubspec.yaml",
  "flutter/packages",
  "flutter/apps",
];

/**
 * @param {string} repoRoot
 * @returns {{ findings: string[], ok: boolean }}
 */
export function checkMonorepoLayout(repoRoot) {
  const findings = [];

  for (const dir of FORBIDDEN_ROOT_DIRS) {
    const abs = join(repoRoot, dir);
    if (existsSync(abs) && statSync(abs).isDirectory()) {
      findings.push(
        `forbidden monorepo-root directory \`${dir}/\` (Next lives in web/NextJS/; Dart in flutter/)`,
      );
    }
  }

  if (existsSync(join(repoRoot, "pubspec.yaml"))) {
    findings.push(
      "forbidden monorepo-root `pubspec.yaml` (Melos workspace is `flutter/pubspec.yaml`)",
    );
  }

  const rootPkgPath = join(repoRoot, "package.json");
  if (existsSync(rootPkgPath)) {
    let rootPkg;
    try {
      rootPkg = JSON.parse(readFileSync(rootPkgPath, "utf8"));
    } catch (err) {
      findings.push(`root package.json is not valid JSON: ${err.message}`);
      rootPkg = null;
    }
    if (rootPkg) {
      const deps = {
        ...(rootPkg.dependencies || {}),
        ...(rootPkg.devDependencies || {}),
      };
      if (deps.next) {
        findings.push(
          "root package.json must not depend on `next` (app is web/NextJS)",
        );
      }
      if (deps.react || deps["react-dom"]) {
        findings.push(
          "root package.json must not depend on React (app is web/NextJS)",
        );
      }
    }
  }

  for (const rel of REQUIRED_PATHS) {
    if (!existsSync(join(repoRoot, rel))) {
      findings.push(`missing required path \`${rel}\``);
    }
  }

  // No Dart package pubspecs outside flutter/ (skip node_modules, .git, caches).
  const stray = findStrayPubspecs(repoRoot);
  for (const rel of stray) {
    findings.push(
      `Dart package outside flutter/: \`${rel}\` (keep all pubspecs under flutter/)`,
    );
  }

  return { findings, ok: findings.length === 0 };
}

/**
 * @param {string} repoRoot
 * @returns {string[]}
 */
export function findStrayPubspecs(repoRoot) {
  const skipDirs = new Set([
    ".git",
    "node_modules",
    ".dart_tool",
    "build",
    ".next",
    "coverage",
    ".cache",
    "requirements",
  ]);
  const out = [];

  function walk(dir) {
    let entries;
    try {
      entries = readdirSync(dir, { withFileTypes: true });
    } catch {
      return;
    }
    for (const ent of entries) {
      if (ent.name.startsWith(".") && ent.name !== ".github") {
        if (skipDirs.has(ent.name)) continue;
      }
      if (skipDirs.has(ent.name)) continue;
      const abs = join(dir, ent.name);
      if (ent.isDirectory()) {
        const rel = relative(repoRoot, abs).replace(/\\/g, "/");
        if (rel === "flutter" || rel.startsWith("flutter/")) continue;
        walk(abs);
      } else if (ent.name === "pubspec.yaml") {
        const rel = relative(repoRoot, abs).replace(/\\/g, "/");
        if (!rel.startsWith("flutter/")) out.push(rel);
      }
    }
  }

  walk(repoRoot);
  return out;
}

const isMain =
  process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const { findings } = checkMonorepoLayout(repoRoot);
  const text = [
    "## Monorepo layout scan",
    "",
    findings.length
      ? findings.map((f) => `- ${f}`).join("\n")
      : "Layout OK: Next under `web/NextJS/`, Dart under `flutter/`.",
    "",
  ].join("\n");
  if (process.env.GITHUB_STEP_SUMMARY) {
    writeFileSync(process.env.GITHUB_STEP_SUMMARY, text, { flag: "a" });
  }
  console.log(text);
  if (findings.length) {
    console.error("::error::Monorepo layout scan failed");
    process.exit(1);
  }
  console.log("monorepo-layout: ok");
}

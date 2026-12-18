#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-debug-docs.mjs */
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  checkDebugDocs,
  debugMdMentionsMarker,
  hasForbiddenNextDebugTree,
} from "../../scripts/ci/check-debug-docs.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

const GOOD_MD = `# Debug

Flutter operator verification for windows_host.
Use the verify-destiny-flutter skill for dry-run evidence.
`;

function makeTree(root, { md = GOOD_MD, withNextDebug = false } = {}) {
  writeFileSync(join(root, "DEBUG.md"), md);
  if (withNextDebug) {
    mkdirSync(join(root, "web/NextJS/src/app/debug"), { recursive: true });
    writeFileSync(
      join(root, "web/NextJS/src/app/debug/layout.tsx"),
      "export default function L(){return null}",
    );
  }
}

ok("debugMdMentionsMarker substring match", () => {
  if (!debugMdMentionsMarker("see windows_host here", "windows_host")) {
    throw new Error("should match");
  }
  if (debugMdMentionsMarker("no host named", "windows_host")) {
    throw new Error("should miss");
  }
});

ok("hasForbiddenNextDebugTree detects reintroduction", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-forbid-"));
  try {
    makeTree(root, { withNextDebug: true });
    if (!hasForbiddenNextDebugTree(root)) throw new Error("expected true");
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("complete Flutter DEBUG.md passes", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-ok-"));
  try {
    makeTree(root);
    const { ok: passed, findings } = checkDebugDocs(root);
    if (!passed) throw new Error(JSON.stringify(findings));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("missing Flutter marker fails", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-miss-"));
  try {
    makeTree(root, { md: "# Debug\nFlutter only\n" });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("windows_host"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("reintroduced Next debug tree fails", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-next-"));
  try {
    makeTree(root, { withNextDebug: true });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("web/NextJS/src/app/debug"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("DEBUG.md mentioning retired Node path fails", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-ref-"));
  try {
    makeTree(root, {
      md: GOOD_MD + "\nSee also web/NextJS for legacy.\n",
    });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("must not reference"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

console.log("check-debug-docs.self-test: ok");

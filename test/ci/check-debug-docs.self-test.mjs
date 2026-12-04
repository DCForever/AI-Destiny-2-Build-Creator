#!/usr/bin/env node
/** Fail-closed fixtures for scripts/ci/check-debug-docs.mjs */
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  checkDebugDocs,
  debugMdMentionsRoute,
  layoutHasProductionNotFound,
  listDebugRoutes,
} from "../../scripts/ci/check-debug-docs.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

const GOOD_LAYOUT = `
import { notFound } from "next/navigation";
export default function DebugLayout({ children }) {
  if (process.env.NODE_ENV === "production") {
    notFound();
  }
  return children;
}
`;

function makeTree(root, { md, routes = ["sets", "builds"], layout = GOOD_LAYOUT }) {
  mkdirSync(join(root, "web/NextJS/src/app/debug"), { recursive: true });
  for (const r of routes) {
    mkdirSync(join(root, "web/NextJS/src/app/debug", r), { recursive: true });
    writeFileSync(
      join(root, "web/NextJS/src/app/debug", r, "page.tsx"),
      "export default function Page(){return null}",
    );
  }
  writeFileSync(join(root, "web/NextJS/src/app/debug/layout.tsx"), layout);
  writeFileSync(join(root, "DEBUG.md"), md);
}

ok("listDebugRoutes finds page.tsx dirs", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-list-"));
  try {
    makeTree(root, {
      md: "/debug/sets\n/debug/builds\n",
      routes: ["sets", "builds", "catalog"],
    });
    // catalog missing from md but still listed
    const routes = listDebugRoutes(join(root, "web/NextJS/src/app/debug"));
    if (JSON.stringify(routes) !== JSON.stringify(["builds", "catalog", "sets"])) {
      throw new Error(JSON.stringify(routes));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("debugMdMentionsRoute requires /debug/<name>", () => {
  if (!debugMdMentionsRoute("see `/debug/llm-propose`", "llm-propose")) {
    throw new Error("should match");
  }
  if (debugMdMentionsRoute("llm-propose without path", "llm-propose")) {
    throw new Error("bare name must not count");
  }
});

ok("layoutHasProductionNotFound requires both gates", () => {
  if (!layoutHasProductionNotFound(GOOD_LAYOUT)) throw new Error("good");
  if (layoutHasProductionNotFound('if (process.env.NODE_ENV === "production") {}')) {
    throw new Error("missing notFound");
  }
  if (layoutHasProductionNotFound("notFound();")) {
    throw new Error("missing NODE_ENV");
  }
});

ok("complete DEBUG.md + layout passes", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-ok-"));
  try {
    makeTree(root, {
      md: "| [`/debug/sets`](...) |\n| [`/debug/builds`](...) |\n",
      routes: ["sets", "builds"],
    });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (!passed) throw new Error(JSON.stringify(findings));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("missing route in DEBUG.md fails", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-miss-"));
  try {
    makeTree(root, {
      md: "| `/debug/sets` |\n",
      routes: ["sets", "synergy-gaps"],
    });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("/debug/synergy-gaps"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

ok("missing production notFound fails", () => {
  const root = mkdtempSync(join(tmpdir(), "debug-docs-prod-"));
  try {
    makeTree(root, {
      md: "/debug/sets\n",
      routes: ["sets"],
      layout: "export default function L({children}){return children}",
    });
    const { ok: passed, findings } = checkDebugDocs(root);
    if (passed) throw new Error("expected fail");
    if (!findings.some((f) => f.includes("notFound"))) {
      throw new Error(JSON.stringify(findings));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

console.log("check-debug-docs.self-test: ok");

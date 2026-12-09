/**
 * Lint: Drift / SQLite addColumn (and ALTER TABLE … ADD COLUMN via
 * customStatement) in flutter/packages/db must sit inside transaction(
 * or an *IfMissing helper / if-missing contains-guard.
 * Catches tear-offs (`.forEach(m.addColumn)`), helpers outside onUpgrade,
 * and customStatement SQL — not only bare `m.addColumn(` in onUpgrade.
 * Self-tests: test/ci/check-drift-onupgrade-addcolumn.self-test.mjs
 */
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

export function stripComments(src) {
  let out = "";
  let i = 0;
  while (i < src.length) {
    if (src[i] === "/" && src[i + 1] === "/") {
      i += 2;
      while (i < src.length && src[i] !== "\n") i += 1;
      continue;
    }
    if (src[i] === "/" && src[i + 1] === "*") {
      i += 2;
      while (i < src.length && !(src[i] === "*" && src[i + 1] === "/")) i += 1;
      i += 2;
      continue;
    }
    if (src[i] === "'" || src[i] === '"' || src[i] === "`") {
      const q = src[i];
      out += src[i++];
      while (i < src.length) {
        if (src[i] === "\\") {
          out += src[i++];
          if (i < src.length) out += src[i++];
          continue;
        }
        out += src[i];
        if (src[i] === q) {
          i += 1;
          break;
        }
        i += 1;
      }
      continue;
    }
    out += src[i++];
  }
  return out;
}

function lineNumberAt(src, index) {
  let line = 1;
  for (let i = 0; i < index && i < src.length; i++) {
    if (src[i] === "\n") line += 1;
  }
  return line;
}

/**
 * True if index `pos` inside `body` sits within a `transaction(` call's
 * argument list / callback (paren-matched from each transaction().
 */
export function isInsideTransactionCall(body, pos) {
  return isInsideMatchingCall(body, pos, /\btransaction\s*\(/g);
}

/**
 * True if `pos` sits inside a call whose callee matches `*IfMissing(`.
 */
export function isInsideIfMissingCall(body, pos) {
  return isInsideMatchingCall(body, pos, /\w*IfMissing\s*\(/gi);
}

/**
 * True if `pos` sits inside a function/method named `*IfMissing`.
 */
export function isInsideIfMissingFunction(body, pos) {
  const re =
    /\b(?:Future(?:\s*<[^>]*>)?\s+)?(?:void\s+)?(\w*IfMissing)\s*\([^)]*\)\s*(?:async\s*)?\{/gi;
  let m;
  while ((m = re.exec(body))) {
    const openBrace = m.index + m[0].length - 1;
    if (openBrace >= pos) continue;
    let depth = 0;
    for (let i = openBrace; i < body.length; i++) {
      if (body[i] === "{") depth += 1;
      else if (body[i] === "}") {
        depth -= 1;
        if (depth === 0) {
          if (pos > openBrace && pos < i) return true;
          break;
        }
      }
    }
  }
  return false;
}

function isInsideMatchingCall(body, pos, re) {
  let m;
  const local = new RegExp(re.source, re.flags.includes("g") ? re.flags : `${re.flags}g`);
  while ((m = local.exec(body))) {
    const open = m.index + m[0].length - 1; // '('
    if (open >= pos) continue;
    let depth = 0;
    for (let i = open; i < body.length; i++) {
      if (body[i] === "(") depth += 1;
      else if (body[i] === ")") {
        depth -= 1;
        if (depth === 0) {
          if (pos > open && pos < i) return true;
          break;
        }
      }
    }
  }
  return false;
}

/**
 * True if the addColumn / ADD COLUMN site at `pos` is if-missing guarded:
 * - inside `*IfMissing(` args or `*IfMissing` function body
 * - or preceding ~240 chars open an `if (` + contains/missing column check
 */
export function isIfMissingGuarded(body, pos) {
  if (isInsideIfMissingCall(body, pos)) return true;
  if (isInsideIfMissingFunction(body, pos)) return true;
  const windowStart = Math.max(0, pos - 240);
  const before = body.slice(windowStart, pos);
  if (/_?addColumnIfMissing\s*\(\s*$/i.test(before)) return true;
  if (/\w*IfMissing\s*\(\s*$/i.test(before)) return true;
  // Inline: if (!cols.contains(...)) { ... addColumn
  if (
    /if\s*\(\s*!?\s*[\w.]*contain/i.test(before) &&
    /\{[^}]*$/s.test(before)
  ) {
    return true;
  }
  return false;
}

/** Call form: `m.addColumn(` / `addColumn(`. */
const ADD_COLUMN_CALL_RE = /\b(?:\w+\.)?addColumn\s*\(/g;
/**
 * Tear-off form: `m.addColumn` not followed by `(` (e.g. `.forEach(m.addColumn)`).
 * `\baddColumn\b` does not match inside `addColumnIfMissing`.
 */
const ADD_COLUMN_TEAROFF_RE = /\b(?:\w+\.)?addColumn\b(?!\s*\()/g;
/** `customStatement('… ADD COLUMN …')` (single-line string args). */
const CUSTOM_STATEMENT_ADD_COLUMN_RE =
  /\bcustomStatement\s*\(\s*(['"`])(?:\\.|(?!\1)[\s\S])*?\bADD\s+COLUMN\b(?:\\.|(?!\1)[\s\S])*?\1/gi;

/**
 * Collect bare addColumn / ADD COLUMN sites in a source file.
 * @param {string} src
 * @param {string} [filePath]
 * @returns {{ path: string, line: number, detail: string }[]}
 */
export function findBareAddColumns(src, filePath = "") {
  const findings = [];
  const clean = stripComments(src);
  const consider = (pos, detail) => {
    if (isInsideTransactionCall(clean, pos)) return;
    if (isIfMissingGuarded(clean, pos)) return;
    findings.push({
      path: filePath,
      line: lineNumberAt(clean, pos),
      detail,
    });
  };

  ADD_COLUMN_CALL_RE.lastIndex = 0;
  let m;
  while ((m = ADD_COLUMN_CALL_RE.exec(clean))) {
    consider(m.index, m[0].trim());
  }

  ADD_COLUMN_TEAROFF_RE.lastIndex = 0;
  while ((m = ADD_COLUMN_TEAROFF_RE.exec(clean))) {
    // Skip if this position was already covered as a call (`addColumn(`).
    const after = clean.slice(m.index + m[0].length).match(/^\s*\(/);
    if (after) continue;
    consider(m.index, m[0].trim() + " (tear-off)");
  }

  CUSTOM_STATEMENT_ADD_COLUMN_RE.lastIndex = 0;
  while ((m = CUSTOM_STATEMENT_ADD_COLUMN_RE.exec(clean))) {
    consider(m.index, "customStatement(... ADD COLUMN ...)");
  }

  return findings;
}

/**
 * @deprecated Prefer findBareAddColumns (whole-file). Kept for callers that
 * still pass onUpgrade-shaped fixtures; now delegates to whole-file scan.
 */
export function findBareOnUpgradeAddColumns(src, filePath = "") {
  return findBareAddColumns(src, filePath);
}

/** @deprecated onUpgrade-only scan removed; kept for import stability. */
export function findOnUpgradeBodies(src) {
  const clean = stripComments(src);
  const bodies = [];
  const re = /\bonUpgrade\s*[:(]/g;
  let m;
  while ((m = re.exec(clean))) {
    let i = m.index + m[0].length;
    while (i < clean.length && clean[i] !== "{") {
      i += 1;
      if (i - m.index > 400) break;
    }
    if (clean[i] !== "{") continue;
    const start = i;
    let depth = 0;
    for (; i < clean.length; i++) {
      if (clean[i] === "{") depth += 1;
      else if (clean[i] === "}") {
        depth -= 1;
        if (depth === 0) {
          bodies.push({
            start,
            end: i + 1,
            body: clean.slice(start, i + 1),
          });
          break;
        }
      }
    }
  }
  return bodies;
}

export function listDartFilesUnder(root) {
  const out = [];
  const walk = (dir) => {
    let entries;
    try {
      entries = readdirSync(dir);
    } catch {
      return;
    }
    for (const name of entries) {
      if (name === "." || name === "..") continue;
      const p = join(dir, name);
      let st;
      try {
        st = statSync(p);
      } catch {
        continue;
      }
      if (st.isDirectory()) {
        if (name === "node_modules" || name === ".dart_tool" || name === "build") {
          continue;
        }
        walk(p);
      } else if (name.endsWith(".dart") && !name.endsWith(".g.dart")) {
        out.push(p.replace(/\\/g, "/"));
      }
    }
  };
  walk(root);
  return out;
}

/**
 * Scan repo paths (absolute or cwd-relative). Default: flutter/packages/db.
 * @param {{ roots?: string[], readFile?: Function }} [opts]
 */
export function scanDriftOnUpgradeAddColumns(opts = {}) {
  const roots = opts.roots || ["flutter/packages/db"];
  const readFile = opts.readFile || ((p) => readFileSync(p, "utf8"));
  const findings = [];
  for (const root of roots) {
    for (const file of listDartFilesUnder(root)) {
      let src;
      try {
        src = readFile(file);
      } catch {
        continue;
      }
      for (const f of findBareAddColumns(src, file)) {
        findings.push(f);
      }
    }
  }
  return findings;
}

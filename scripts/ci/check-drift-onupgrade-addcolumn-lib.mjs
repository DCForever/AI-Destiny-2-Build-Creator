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
 * - or preceding ~320 chars open an `if (` + contains/missing column check
 * - or PRAGMA table_info / columnNames → hadColumn/hasColumn gate
 */
export function isIfMissingGuarded(body, pos) {
  if (isInsideIfMissingCall(body, pos)) return true;
  if (isInsideIfMissingFunction(body, pos)) return true;
  const windowStart = Math.max(0, pos - 320);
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
  // PRAGMA table_info / columnNames → hadColumn / hasColumn gate:
  //   final cols = await ex.columnNames(...);
  //   final hadColumn = cols.contains('x');
  //   if (!hadColumn) { exec(... ADD COLUMN ...); }
  if (
    /(?:columnNames|table_info)\s*\(/i.test(before) &&
    /\.contains\s*\(/i.test(before) &&
    /if\s*\(\s*!\s*(?:hadColumn|hasColumn)\s*\)/i.test(before) &&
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
/** `customStatement('… ADD COLUMN …')` (string literal args). */
const CUSTOM_STATEMENT_ADD_COLUMN_RE =
  /\bcustomStatement\s*\(\s*(['"`])(?:\\.|(?!\1)[\s\S])*?\bADD\s+COLUMN\b(?:\\.|(?!\1)[\s\S])*?\1/gi;
/**
 * `customStatement(<non-literal>)` — dynamic SQL bypass (Skeptic #121).
 * Matches identifier / dotted receiver args, not string/raw literals.
 */
const CUSTOM_STATEMENT_VAR_RE =
  /\bcustomStatement\s*\(\s*(?![\'"`])([A-Za-z_][\w.]*)\s*\)/g;
/**
 * `customStatement(buildSql())` / `customStatement(obj.build())` — function-call
 * args that hide ADD COLUMN SQL (Skeptic follow-up).
 */
const CUSTOM_STATEMENT_CALL_RE =
  /\bcustomStatement\s*\(\s*(?![\'"`])([A-Za-z_][\w.]*)\s*\(/g;

/**
 * Simple same-file `const`/`final`/`var` string assignments.
 * @param {string} clean
 * @returns {Map<string, string>} name → literal contents
 */
export function collectSimpleStringAssignments(clean) {
  const map = new Map();
  const re =
    /\b(?:const|final|var)\s+([A-Za-z_][\w]*)\s*=\s*(r)?(['"`])((?:\\.|(?!\3)[\s\S])*?)\3/g;
  let m;
  while ((m = re.exec(clean))) {
    map.set(m[1], m[4]);
  }
  return map;
}

/**
 * Find `exec(` / `execute(` calls whose SQL contains ADD COLUMN — either
 * literally in the argument text, or via a simple same-file string variable.
 * Uses paren matching so multi-line / triple-quoted Dart strings stay accurate.
 * @param {string} clean
 * @returns {{ index: number, detail: string }[]}
 */
export function findExecAddColumnCalls(clean) {
  const out = [];
  const strings = collectSimpleStringAssignments(clean);
  const re = /\b(?:exec|execute)\s*\(/gi;
  let m;
  while ((m = re.exec(clean))) {
    const open = m.index + m[0].length - 1;
    let depth = 0;
    let end = -1;
    for (let i = open; i < clean.length; i++) {
      if (clean[i] === "(") depth += 1;
      else if (clean[i] === ")") {
        depth -= 1;
        if (depth === 0) {
          end = i;
          break;
        }
      }
    }
    if (end < 0) continue;
    const args = clean.slice(open + 1, end).trim();
    if (/\bADD\s+COLUMN\b/i.test(args)) {
      out.push({ index: m.index, detail: "exec/execute(... ADD COLUMN ...)" });
      continue;
    }
    const id = args.match(/^([A-Za-z_][\w]*)$/);
    if (id && strings.has(id[1]) && /\bADD\s+COLUMN\b/i.test(strings.get(id[1]))) {
      out.push({
        index: m.index,
        detail: `exec/execute(<var: ${id[1]} ADD COLUMN>)`,
      });
    }
  }
  return out;
}

/**
 * Narrow allowlist for the generic customStatement executor pipe.
 * Match on repo-relative path suffix + enclosing class + method — never a
 * bare function name alone (Skeptic follow-up: any `exec` was too broad).
 *
 * DriftEnsureUpgradeExecutor.exec splits multi-statement SQL and forwards
 * each part via customStatement(part). Call sites must still guard ADD
 * COLUMN; this entry only exempts that forwarder.
 */
export const CUSTOM_STATEMENT_VAR_ALLOWLIST = [
  {
    pathSuffix: "flutter/packages/db/lib/src/ensure_upgrades.dart",
    className: "DriftEnsureUpgradeExecutor",
    functionName: "exec",
    detail: "DriftEnsureUpgradeExecutor.exec → customStatement(part)",
  },
];

const NON_FUNCTION_NAMES = new Set([
  "if",
  "for",
  "while",
  "switch",
  "catch",
  "do",
  "else",
  "try",
  "sync",
  "async",
]);

/**
 * Enclosing Dart function/method name for index `pos`, or null.
 * @param {string} body
 * @param {number} pos
 * @returns {string|null}
 */
export function enclosingFunctionName(body, pos) {
  // Prefer typed/async method forms: `Future<void> exec(...) async {`
  // and skip control-flow (`for (`, `if (`).
  const re =
    /\b(?:Future(?:\s*<[^>]*>)?\s+|void\s+|int\s+|bool\s+|String\s+|dynamic\s+)?([A-Za-z_][\w]*)\s*\([^;{}]*\)\s*(?:async\s*)?\{/g;
  let best = null;
  let bestOpen = -1;
  let m;
  while ((m = re.exec(body))) {
    if (NON_FUNCTION_NAMES.has(m[1])) continue;
    const openBrace = m.index + m[0].length - 1;
    if (openBrace >= pos) continue;
    let depth = 0;
    for (let i = openBrace; i < body.length; i++) {
      if (body[i] === "{") depth += 1;
      else if (body[i] === "}") {
        depth -= 1;
        if (depth === 0) {
          if (pos > openBrace && pos < i && openBrace >= bestOpen) {
            best = m[1];
            bestOpen = openBrace;
          }
          break;
        }
      }
    }
  }
  return best;
}

/**
 * Enclosing Dart class name for index `pos`, or null.
 * @param {string} body
 * @param {number} pos
 * @returns {string|null}
 */
export function enclosingClassName(body, pos) {
  const re =
    /\b(?:abstract\s+|sealed\s+|base\s+|final\s+|mixin\s+)?class\s+([A-Za-z_][\w]*)\b[^{]*\{/g;
  let best = null;
  let bestOpen = -1;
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
          if (pos > openBrace && pos < i && openBrace >= bestOpen) {
            best = m[1];
            bestOpen = openBrace;
          }
          break;
        }
      }
    }
  }
  return best;
}

/**
 * @param {string} filePath
 * @param {string} clean
 * @param {number} pos
 */
export function isAllowlistedCustomStatementVar(filePath, clean, pos) {
  const norm = (filePath || "").replace(/\\/g, "/");
  const fn = enclosingFunctionName(clean, pos);
  if (!fn) return false;
  const cls = enclosingClassName(clean, pos);
  return CUSTOM_STATEMENT_VAR_ALLOWLIST.some(
    (a) =>
      norm.endsWith(a.pathSuffix) &&
      fn === a.functionName &&
      cls === a.className,
  );
}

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

  CUSTOM_STATEMENT_VAR_RE.lastIndex = 0;
  while ((m = CUSTOM_STATEMENT_VAR_RE.exec(clean))) {
    if (isAllowlistedCustomStatementVar(filePath, clean, m.index)) continue;
    consider(m.index, `customStatement(<var: ${m[1]}>)`);
  }

  CUSTOM_STATEMENT_CALL_RE.lastIndex = 0;
  while ((m = CUSTOM_STATEMENT_CALL_RE.exec(clean))) {
    if (isAllowlistedCustomStatementVar(filePath, clean, m.index)) continue;
    consider(m.index, `customStatement(<call: ${m[1]}()>)`);
  }

  for (const hit of findExecAddColumnCalls(clean)) {
    consider(hit.index, hit.detail);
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

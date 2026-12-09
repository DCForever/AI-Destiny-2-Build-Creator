/**
 * Lint: Drift onUpgrade must not call addColumn outside a transaction(
 * unless routed through an if-missing helper (*IfMissing* / _addColumnIfMissing).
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
 * Find `onUpgrade:` / `onUpgrade (` callback bodies (brace-matched).
 * @returns {{ start: number, end: number, body: string }[]}
 */
export function findOnUpgradeBodies(src) {
  const clean = stripComments(src);
  const bodies = [];
  const re = /\bonUpgrade\s*[:(]/g;
  let m;
  while ((m = re.exec(clean))) {
    let i = m.index + m[0].length;
    // Skip to first `{` of the callback (may be after Migrator m, ... ) async {
    while (i < clean.length && clean[i] !== "{") {
      // Stop if we hit another top-level property before a body.
      if (clean[i] === "," && !/[(\[]/.test(clean.slice(m.index, i))) {
        // no body yet — keep scanning for `{`
      }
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

/**
 * True if index `pos` inside `body` sits within a `transaction(` call's
 * argument list / callback (paren-matched from each transaction().
 */
export function isInsideTransactionCall(body, pos) {
  const re = /\btransaction\s*\(/g;
  let m;
  while ((m = re.exec(body))) {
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
 * True if the addColumn call at `pos` is inside an if-missing style guard:
 * - call target / nearby identifier matches /IfMissing/i
 * - or preceding ~200 chars contain `if (` + contains/missing column check
 *   wrapping the call (simple heuristic: line or prior stmt references
 *   `_addColumnIfMissing` / `addColumnIfMissing` / `*IfMissing(`).
 */
export function isIfMissingGuarded(body, pos) {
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

const ADD_COLUMN_RE = /\b(?:m\.)?addColumn\s*\(/g;

/**
 * @param {string} src
 * @param {string} [filePath]
 * @returns {{ path: string, line: number, detail: string }[]}
 */
export function findBareOnUpgradeAddColumns(src, filePath = "") {
  const findings = [];
  const clean = stripComments(src);
  const bodies = findOnUpgradeBodies(clean);
  for (const { start, body } of bodies) {
    ADD_COLUMN_RE.lastIndex = 0;
    let m;
    while ((m = ADD_COLUMN_RE.exec(body))) {
      const pos = m.index;
      if (isInsideTransactionCall(body, pos)) continue;
      if (isIfMissingGuarded(body, pos)) continue;
      const abs = start + pos;
      findings.push({
        path: filePath,
        line: lineNumberAt(clean, abs),
        detail: m[0].trim(),
      });
    }
  }
  return findings;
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
      for (const f of findBareOnUpgradeAddColumns(src, file)) {
        findings.push(f);
      }
    }
  }
  return findings;
}

#!/usr/bin/env node
/**
 * Private one-shot: fetch dim.gg loadouts for creator_links, resolve item /
 * plug hashes via local Bungie Manifest caches, and write weapon +
 * aspect/fragment/mod display names (no instance ids) under
 * /cursor/stores/bot/destiny-private/benchmark-out/.
 *
 * Never commit the output. Not for CI.
 *
 * Usage (repo root):
 *   node scripts/benchmark/enrich-creator-plugs-weapons.mjs
 *
 * Env:
 *   MANIFEST_ITEMS_CACHE  (default /tmp/bungie-manifest/items.json)
 *   ENRICH_OUT            (default private benchmark-out)
 *   DELAY_MS              (default 80)
 *   ENRICH_LIMIT          (optional cap for smoke runs)
 */
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { assertSafeOutPath } from "../ci/benchmark-out-guard.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");
const LINKS_PATH = path.join(
  REPO_ROOT,
  "flutter/packages/domain/test/fixtures/benchmark/creator_links.json",
);
const ITEMS_PATH =
  process.env.MANIFEST_ITEMS_CACHE || "/tmp/bungie-manifest/items.json";
const DELAY_MS = Number(process.env.DELAY_MS || 80);
const LIMIT = process.env.ENRICH_LIMIT
  ? Number(process.env.ENRICH_LIMIT)
  : Infinity;
const USER_AGENT = "dbd45-synergy-coverage/1.0 (+private enrich; one-shot)";

function resolveEnrichOutDir() {
  return assertSafeOutPath(
    process.env.ENRICH_OUT ||
      "/cursor/stores/bot/destiny-private/benchmark-out",
    {
      envName: "ENRICH_OUT",
      alwaysRefuseInRepo: true,
      repoRoot: REPO_ROOT,
    },
  );
}

const WEAPON_BUCKETS = new Set([
  1498876634, // kinetic
  2465295065, // energy
  953998645, // power
]);
const SUBCLASS_BUCKET = 3284755031;

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

function dimIdFromUrl(url) {
  try {
    const u = new URL(url);
    const parts = u.pathname.split("/").filter(Boolean);
    return parts[0] || null;
  } catch {
    return null;
  }
}

async function fetchText(url) {
  const res = await fetch(url, {
    headers: { "User-Agent": USER_AGENT, Accept: "text/html,application/json" },
    redirect: "follow",
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.text();
}

function extractLoadout(html) {
  const release = html.match(
    /href="(https:\/\/app\.destinyitemmanager\.com\/loadouts\?loadout=[^"]+)"/i,
  );
  const any = html.match(/href="([^"]*loadout=[^"]+)"/i);
  const href = (release && release[1]) || (any && any[1]);
  if (!href) return null;
  const q = href.indexOf("loadout=");
  if (q < 0) return null;
  let raw = href.slice(q + "loadout=".length);
  const amp = raw.indexOf("&");
  if (amp >= 0) raw = raw.slice(0, amp);
  try {
    return JSON.parse(decodeURIComponent(raw));
  } catch {
    try {
      return JSON.parse(raw);
    } catch {
      return null;
    }
  }
}

function displayName(def) {
  const n = def?.displayProperties?.name;
  return typeof n === "string" ? n.trim() : "";
}

function isExotic(def) {
  const inv = def?.inventory;
  if (!inv || typeof inv !== "object") return false;
  return inv.tierType === 6 || inv.tierTypeName === "Exotic";
}

function bucketOf(def) {
  const inv = def?.inventory;
  if (!inv || typeof inv !== "object") return null;
  return typeof inv.bucketTypeHash === "number" ? inv.bucketTypeHash : null;
}

function plugCategory(def) {
  const plug = def?.plug;
  if (!plug || typeof plug !== "object") return "";
  return String(plug.plugCategoryIdentifier || "").toLowerCase();
}

function classifyPlug(def) {
  const cat = plugCategory(def);
  const typeName = String(def?.itemTypeDisplayName || "").toLowerCase();
  if (cat.includes(".aspects") || typeName.includes("aspect")) return "aspect";
  if (cat.includes(".fragments") || typeName.includes("fragment")) {
    return "fragment";
  }
  // Armor mods: enhancements.v2_* / "Armor Mod" display — not subclass plugs.
  if (
    cat.startsWith("enhancements.") ||
    typeName.includes("armor mod") ||
    typeName.includes("general armor mod")
  ) {
    return "mod";
  }
  return null;
}

function uniqueNames(names) {
  const seen = new Set();
  const out = [];
  for (const n of names) {
    const t = (n || "").trim();
    if (!t) continue;
    const key = t.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(t);
  }
  return out;
}

function collectFromLoadout(loadout, itemsByHash) {
  const weapons = [];
  const aspects = [];
  const fragments = [];
  const mods = [];

  for (const eq of loadout.equipped || []) {
    const hash = eq.hash ?? eq.itemHash;
    if (typeof hash !== "number") continue;
    const def = itemsByHash.get(hash);
    if (!def) continue;
    const bucket = bucketOf(def);
    const name = displayName(def);

    if (WEAPON_BUCKETS.has(bucket) || def.itemType === 3) {
      // Non-exotic combat weapons only (oracle / peer Uses).
      if (name && !isExotic(def)) weapons.push(name);
      continue;
    }

    if (bucket === SUBCLASS_BUCKET || def.itemType === 16) {
      const so = eq.socketOverrides;
      if (so && typeof so === "object") {
        for (const plugHash of Object.values(so)) {
          if (typeof plugHash !== "number") continue;
          const plugDef = itemsByHash.get(plugHash);
          if (!plugDef) continue;
          const kind = classifyPlug(plugDef);
          const pn = displayName(plugDef);
          if (!pn || !kind) continue;
          if (kind === "aspect") aspects.push(pn);
          else if (kind === "fragment") fragments.push(pn);
        }
      }
    }
  }

  const parameters = loadout.parameters || {};
  const modHashes = parameters.mods;
  if (Array.isArray(modHashes)) {
    for (const h of modHashes) {
      if (typeof h !== "number") continue;
      const def = itemsByHash.get(h);
      if (!def) continue;
      if (classifyPlug(def) !== "mod") continue;
      const n = displayName(def);
      if (n) mods.push(n);
    }
  }
  // modsByBucket may hold per-armor socket plugs (often also in mods).
  const byBucket = parameters.modsByBucket;
  if (byBucket && typeof byBucket === "object") {
    for (const list of Object.values(byBucket)) {
      if (!Array.isArray(list)) continue;
      for (const h of list) {
        if (typeof h !== "number") continue;
        const def = itemsByHash.get(h);
        if (!def || classifyPlug(def) !== "mod") continue;
        const n = displayName(def);
        if (n) mods.push(n);
      }
    }
  }

  return {
    weapons: uniqueNames(weapons),
    aspects: uniqueNames(aspects),
    fragments: uniqueNames(fragments),
    mods: uniqueNames(mods),
    notes: (loadout.notes || "").toString(),
  };
}

async function loadManifestIndex() {
  const raw = JSON.parse(await readFile(ITEMS_PATH, "utf8"));
  const map = new Map();
  for (const [k, v] of Object.entries(raw)) {
    if (!v || typeof v !== "object") continue;
    const hash = Number(k) || (typeof v.hash === "number" ? v.hash : null);
    if (hash == null) continue;
    map.set(hash, v);
  }
  return map;
}

async function main() {
  const OUT_DIR = resolveEnrichOutDir();
  const linksDoc = JSON.parse(await readFile(LINKS_PATH, "utf8"));
  const builds = linksDoc.builds || [];
  await mkdir(OUT_DIR, { recursive: true });

  console.log(`Loading manifest items from ${ITEMS_PATH}…`);
  const itemsByHash = await loadManifestIndex();
  console.log(`Manifest items indexed: ${itemsByHash.size}`);

  const byDimId = {};
  let ok = 0;
  let failed = 0;
  let withWeapons = 0;
  let withAspects = 0;
  let withFragments = 0;
  let withMods = 0;

  const total = Math.min(builds.length, LIMIT);
  for (let i = 0; i < total; i++) {
    const row = builds[i];
    const dim = row.dim;
    const dimId = dimIdFromUrl(dim);
    if (!dimId) {
      failed += 1;
      continue;
    }
    process.stdout.write(`\r[${i + 1}/${total}] ${dimId}   `);
    try {
      const html = await fetchText(dim);
      const loadout = extractLoadout(html);
      if (!loadout) {
        failed += 1;
        await sleep(DELAY_MS);
        continue;
      }
      const collected = collectFromLoadout(loadout, itemsByHash);
      const entry = {
        dimId,
        name: row.name || loadout.name || "",
        path: row.path || "",
        weaponNames: collected.weapons,
        aspectNames: collected.aspects,
        fragmentNames: collected.fragments,
        modNames: collected.mods,
        note: collected.notes.slice(0, 500),
      };
      byDimId[dimId] = entry;
      ok += 1;
      if (entry.weaponNames.length) withWeapons += 1;
      if (entry.aspectNames.length) withAspects += 1;
      if (entry.fragmentNames.length) withFragments += 1;
      if (entry.modNames.length) withMods += 1;
    } catch {
      failed += 1;
    }
    await sleep(DELAY_MS);
  }

  const counts = {
    links: builds.length,
    processed: total,
    ok,
    failed,
    withWeaponNames: withWeapons,
    withAspectNames: withAspects,
    withFragmentNames: withFragments,
    withModNames: withMods,
  };
  const out = {
    generatedAt: new Date().toISOString(),
    source:
      "creator_links.json + dim.gg loadout share + local Manifest items (private)",
    counts,
    byDimId,
  };
  const outPath = path.join(OUT_DIR, "creator_loadout_enrichment.json");
  await writeFile(outPath, `${JSON.stringify(out)}\n`);
  const summaryPath = path.join(
    OUT_DIR,
    "creator_loadout_enrichment.summary.json",
  );
  await writeFile(
    summaryPath,
    `${JSON.stringify({ generatedAt: out.generatedAt, counts }, null, 2)}\n`,
  );
  console.log(`\nWrote ${outPath}`);
  console.log(JSON.stringify(counts, null, 2));
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});

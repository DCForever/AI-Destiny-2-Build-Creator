/**
 * Static synergy coverage table — read-only scan of entity-store descriptions
 * against the curated verb glossary (synergyVerbs.ts) using the same
 * word-boundary tagging rule as ability enrichment (013 deriveAbilityVerbs).
 *
 * Element implication uses impliedElementForVerb (DBR-SYN-013).
 * No optimizer / UI wiring — documentation + CI only.
 */

import {
  getSynergyVerbEntry,
  impliedElementForVerb,
  resolveVerbSubType,
  SYNERGY_VERB_ALIASES,
  SYNERGY_VERB_NAMES,
  type SynergyVerbEntry,
} from "@/data/synergyVerbs";
import type {
  ArtifactRecord,
  AspectRecord,
  ExoticArmorRecord,
  ExoticWeaponRecord,
  FragmentRecord,
  ModRecord,
  OriginTraitRecord,
  PerkRecord,
  SetBonusRecord,
} from "@/lib/manifest/types/records";

/** Match rule id recorded on every hit (013 ability enrichment). */
export const STATIC_COVERAGE_MATCH_RULE =
  "013 deriveAbilityVerbs word-boundary + SYNERGY_VERB_ALIASES";

/**
 * Item-level grade labels for this table.
 * DBR-GUID-001 supported/weak/missing is build evidence-link coverage — not
 * applicable per description row. See docs/synergy/README.md open questions.
 */
export type StaticCoverageGrade = "has synergy" | "no synergy";

export type StaticCoverageCategory =
  | "armor-mod"
  | "artifact-perk"
  | "weapon-perk"
  | "weapon-intrinsic"
  | "origin-trait"
  | "set-bonus"
  | "exotic-armor-perk"
  | "exotic-weapon-perk"
  | "exotic-weapon-catalyst"
  | "aspect"
  | "fragment";

export type StaticCoverageSourceItem = {
  category: StaticCoverageCategory;
  name: string;
  hash: number;
  source: string;
  description: string;
};

export type StaticCoverageRow = {
  category: StaticCoverageCategory;
  name: string;
  hash: number;
  source: string;
  description: string;
  verbsMatched: string[];
  elements: string[];
  grade: StaticCoverageGrade;
  ruleMatched: string;
};

export type StaticCoverageSummary = {
  totalRows: number;
  perCategory: Record<string, number>;
  noSynergyCount: number;
  hasSynergyCount: number;
  perVerb: Record<string, number>;
  manifestVersion: string | null;
};

export type StaticCoverageEntityStores = {
  mods: ModRecord[];
  artifacts: ArtifactRecord[];
  weaponPerks: PerkRecord[];
  originTraits: OriginTraitRecord[];
  setBonuses: SetBonusRecord[];
  exoticArmor: ExoticArmorRecord[];
  exoticWeapons: ExoticWeaponRecord[];
  aspects: AspectRecord[];
  fragments: FragmentRecord[];
};

function escapeRegExp(value: string): string {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function dedupe(values: string[]): string[] {
  return [...new Set(values)];
}

/**
 * Same word-boundary scan as deriveAbilityVerbs (013) — description text only.
 * Does not apply ability hash overrides (those are ability-store specific).
 */
export function matchCuratedVerbsInText(text: string): string[] {
  const found: string[] = [];

  for (const verbName of SYNERGY_VERB_NAMES) {
    const pattern = new RegExp(`\\b${escapeRegExp(verbName)}\\b`, "i");
    if (pattern.test(text)) {
      const canonical = resolveVerbSubType(verbName);
      if (canonical) found.push(canonical);
    }
  }

  for (const [alias, canonical] of Object.entries(SYNERGY_VERB_ALIASES)) {
    const pattern = new RegExp(`\\b${escapeRegExp(alias)}\\b`, "i");
    if (pattern.test(text)) found.push(canonical);
  }

  return dedupe(found);
}

export function elementsForVerbs(verbs: string[]): string[] {
  const out: string[] = [];
  for (const verb of verbs) {
    const element = impliedElementForVerb(verb);
    if (element) out.push(element);
  }
  return dedupe(out);
}

/**
 * Every matched verb must resolve in the curated glossary.
 * Agnostic verbs (element: null) are allowed — Armor Charge, Exhaust, Sliding.
 * Fails closed when a string cannot be resolved or glossary entry is missing.
 */
export function assertVerbsMapCleanly(verbs: string[]): void {
  for (const verb of verbs) {
    const canonical = resolveVerbSubType(verb);
    if (!canonical) {
      throw new Error(
        `Matched verb "${verb}" does not resolve in curated SYNERGY_VERBS`,
      );
    }
    const entry: SynergyVerbEntry | undefined = getSynergyVerbEntry(canonical);
    if (!entry) {
      throw new Error(
        `Matched verb "${verb}" resolved to "${canonical}" but has no glossary entry`,
      );
    }
    // Element-implying verbs must map; agnostic verbs keep element === null.
    if (entry.element !== null) {
      const mapped = impliedElementForVerb(canonical);
      if (mapped !== entry.element) {
        throw new Error(
          `Verb "${canonical}" glossary element ${entry.element} !== implied ${mapped}`,
        );
      }
    }
  }
}

function pushUnique(
  out: StaticCoverageSourceItem[],
  seen: Set<string>,
  item: StaticCoverageSourceItem,
): void {
  const key = `${item.category}:${item.hash}:${item.name}`;
  if (seen.has(key)) return;
  seen.add(key);
  out.push(item);
}

function weaponPerkCategory(perk: PerkRecord): StaticCoverageCategory {
  const type = (perk.plugTypeName ?? "").toLowerCase();
  if (type === "intrinsic") return "weapon-intrinsic";
  if (type.includes("origin trait")) return "origin-trait";
  return "weapon-perk";
}

/** Flatten entity stores into one description row per covered item. */
export function collectStaticCoverageSources(
  stores: StaticCoverageEntityStores,
): StaticCoverageSourceItem[] {
  const out: StaticCoverageSourceItem[] = [];
  const seen = new Set<string>();

  for (const mod of stores.mods) {
    pushUnique(out, seen, {
      category: "armor-mod",
      name: mod.name,
      hash: mod.hash,
      source: "entities/mods",
      description: mod.description ?? "",
    });
  }

  for (const art of stores.artifacts) {
    for (const perk of art.perks ?? []) {
      pushUnique(out, seen, {
        category: "artifact-perk",
        name: perk.name,
        hash: perk.hash,
        source: `entities/artifacts:${art.name}`,
        description: perk.description ?? "",
      });
    }
  }

  for (const perk of stores.weaponPerks) {
    pushUnique(out, seen, {
      category: weaponPerkCategory(perk),
      name: perk.name,
      hash: perk.hash,
      source: "entities/weapon-perks",
      description: perk.description ?? "",
    });
  }

  for (const trait of stores.originTraits) {
    pushUnique(out, seen, {
      category: "origin-trait",
      name: trait.name,
      hash: trait.hash,
      source: "entities/origin-traits",
      description: trait.description ?? "",
    });
  }

  for (const set of stores.setBonuses) {
    for (const perk of set.perks ?? []) {
      pushUnique(out, seen, {
        category: "set-bonus",
        name: `${set.name} ${perk.requiredCount}pc — ${perk.name}`,
        hash: set.hash,
        source: "entities/set-bonuses",
        description: perk.description ?? "",
      });
    }
  }

  for (const armor of stores.exoticArmor) {
    pushUnique(out, seen, {
      category: "exotic-armor-perk",
      name: armor.intrinsic?.name || armor.name,
      hash: armor.hash,
      source: "entities/exotic-armor",
      description: armor.intrinsic?.description ?? "",
    });
  }

  for (const weapon of stores.exoticWeapons) {
    pushUnique(out, seen, {
      category: "exotic-weapon-perk",
      name: weapon.intrinsic?.name || weapon.name,
      hash: weapon.hash,
      source: "entities/exotic-weapons",
      description: weapon.intrinsic?.description ?? "",
    });
    if (weapon.catalyst) {
      pushUnique(out, seen, {
        category: "exotic-weapon-catalyst",
        name: weapon.catalyst.name || `${weapon.name} Catalyst`,
        hash: weapon.hash,
        source: "entities/exotic-weapons",
        description: weapon.catalyst.description ?? "",
      });
    }
  }

  for (const aspect of stores.aspects) {
    pushUnique(out, seen, {
      category: "aspect",
      name: aspect.name,
      hash: aspect.hash,
      source: "entities/aspects",
      description: aspect.description ?? "",
    });
  }

  for (const fragment of stores.fragments) {
    pushUnique(out, seen, {
      category: "fragment",
      name: fragment.name,
      hash: fragment.hash,
      source: "entities/fragments",
      description: fragment.description ?? "",
    });
  }

  return out;
}

export function buildStaticCoverageRow(
  item: StaticCoverageSourceItem,
): StaticCoverageRow {
  const verbsMatched = matchCuratedVerbsInText(item.description);
  assertVerbsMapCleanly(verbsMatched);
  const elements = elementsForVerbs(verbsMatched);
  const hasSynergy = verbsMatched.length > 0;
  return {
    category: item.category,
    name: item.name,
    hash: item.hash,
    source: item.source,
    description: item.description,
    verbsMatched,
    elements,
    grade: hasSynergy ? "has synergy" : "no synergy",
    ruleMatched: hasSynergy ? STATIC_COVERAGE_MATCH_RULE : "no synergy",
  };
}

export function buildStaticCoverageRows(
  sources: StaticCoverageSourceItem[],
): StaticCoverageRow[] {
  return sources.map(buildStaticCoverageRow);
}

export function summarizeStaticCoverage(
  rows: StaticCoverageRow[],
  manifestVersion: string | null = null,
): StaticCoverageSummary {
  const perCategory: Record<string, number> = {};
  const perVerb: Record<string, number> = {};
  let noSynergyCount = 0;
  let hasSynergyCount = 0;

  for (const row of rows) {
    perCategory[row.category] = (perCategory[row.category] ?? 0) + 1;
    if (row.grade === "no synergy") noSynergyCount += 1;
    else hasSynergyCount += 1;
    for (const verb of row.verbsMatched) {
      perVerb[verb] = (perVerb[verb] ?? 0) + 1;
    }
  }

  return {
    totalRows: rows.length,
    perCategory,
    noSynergyCount,
    hasSynergyCount,
    perVerb,
    manifestVersion,
  };
}

function csvEscape(value: string): string {
  if (/[",\n\r]/.test(value)) {
    return `"${value.replace(/"/g, '""')}"`;
  }
  return value;
}

export const STATIC_COVERAGE_CSV_HEADER = [
  "category",
  "item_name",
  "item_hash",
  "source",
  "description",
  "synergy_verbs_matched",
  "elements",
  "grade",
  "rule_matched",
] as const;

export function formatStaticCoverageCsv(rows: StaticCoverageRow[]): string {
  const lines = [STATIC_COVERAGE_CSV_HEADER.join(",")];
  for (const row of rows) {
    lines.push(
      [
        row.category,
        csvEscape(row.name),
        String(row.hash),
        csvEscape(row.source),
        csvEscape(row.description.replace(/\r\n/g, "\n")),
        csvEscape(row.verbsMatched.join("; ")),
        csvEscape(row.elements.join("; ")),
        csvEscape(row.grade),
        csvEscape(row.ruleMatched),
      ].join(","),
    );
  }
  return `${lines.join("\n")}\n`;
}

function sortRecord(rec: Record<string, number>): [string, number][] {
  return Object.entries(rec).sort((a, b) => a[0].localeCompare(b[0]));
}

export function formatStaticCoverageMarkdown(
  rows: StaticCoverageRow[],
  summary: StaticCoverageSummary,
): string {
  const lines: string[] = [];
  lines.push("# Static synergy coverage table");
  lines.push("");
  lines.push(
    "Read-only scan of offline entity-store descriptions against curated synergy verbs.",
  );
  lines.push(
    "Matching rule: word-boundary curated verbs (`013 deriveAbilityVerbs`) + aliases; elements via `impliedElementForVerb` (DBR-SYN-013).",
  );
  lines.push("");
  if (summary.manifestVersion) {
    lines.push(`- Manifest version: \`${summary.manifestVersion}\``);
  }
  lines.push(`- Total rows: **${summary.totalRows}**`);
  lines.push(`- Has synergy: **${summary.hasSynergyCount}**`);
  lines.push(`- No synergy: **${summary.noSynergyCount}**`);
  lines.push("");
  lines.push("## Counts by category");
  lines.push("");
  lines.push("| Category | Count |");
  lines.push("| --- | ---: |");
  for (const [cat, count] of sortRecord(summary.perCategory)) {
    lines.push(`| ${cat} | ${count} |`);
  }
  lines.push("");
  lines.push("## Counts by matched verb");
  lines.push("");
  lines.push("| Verb | Rows |");
  lines.push("| --- | ---: |");
  const verbs = sortRecord(summary.perVerb);
  if (verbs.length === 0) {
    lines.push("| _(none)_ | 0 |");
  } else {
    for (const [verb, count] of verbs) {
      lines.push(`| ${verb} | ${count} |`);
    }
  }
  lines.push("");
  lines.push("## Rows");
  lines.push("");
  lines.push(
    "| Category | Item | Hash | Source | Verbs | Elements | Grade | Rule | Description |",
  );
  lines.push("| --- | --- | --- | --- | --- | --- | --- | --- | --- |");

  const sorted = [...rows].sort((a, b) => {
    const c = a.category.localeCompare(b.category);
    if (c !== 0) return c;
    const n = a.name.localeCompare(b.name);
    if (n !== 0) return n;
    return a.hash - b.hash;
  });

  for (const row of sorted) {
    const desc = row.description.replace(/\|/g, "\\|").replace(/\n/g, " ");
    lines.push(
      `| ${row.category} | ${row.name.replace(/\|/g, "\\|")} | ${row.hash} | ${row.source.replace(/\|/g, "\\|")} | ${row.verbsMatched.join("; ") || "—"} | ${row.elements.join("; ") || "—"} | ${row.grade} | ${row.ruleMatched.replace(/\|/g, "\\|")} | ${desc} |`,
    );
  }
  lines.push("");
  return lines.join("\n");
}

export type StaticCoverageSnapshot = {
  manifestVersion: string | null;
  generatedAt: string;
  sources: StaticCoverageSourceItem[];
};

export function buildSnapshot(
  sources: StaticCoverageSourceItem[],
  manifestVersion: string | null,
): StaticCoverageSnapshot {
  return {
    manifestVersion,
    generatedAt: new Date().toISOString(),
    sources,
  };
}

/** Ensure every source item has exactly one coverage row. */
export function assertCoverageComplete(
  sources: StaticCoverageSourceItem[],
  rows: StaticCoverageRow[],
): void {
  if (sources.length !== rows.length) {
    throw new Error(
      `Coverage row count ${rows.length} !== source count ${sources.length}`,
    );
  }
  const rowKeys = new Set(
    rows.map((r) => `${r.category}:${r.hash}:${r.name}`),
  );
  for (const src of sources) {
    const key = `${src.category}:${src.hash}:${src.name}`;
    if (!rowKeys.has(key)) {
      throw new Error(`Missing coverage row for ${key}`);
    }
  }
}

/** Spot-check helpers for known real items (hashes from live entity extract). */
export function findRowByHash(
  rows: StaticCoverageRow[],
  hash: number,
): StaticCoverageRow | undefined {
  return rows.find((r) => r.hash === hash);
}

export function assertBoltChargeMapsToArc(rows: StaticCoverageRow[]): void {
  // Rolling Storm — Final blows grant Bolt Charge (weapon trait).
  const row = findRowByHash(rows, 3218042543);
  if (!row) {
    throw new Error("Expected Rolling Storm (3218042543) in coverage rows");
  }
  if (!row.verbsMatched.includes("Bolt Charge")) {
    throw new Error(
      `Rolling Storm verbs ${JSON.stringify(row.verbsMatched)} missing Bolt Charge`,
    );
  }
  if (!row.elements.includes("Arc")) {
    throw new Error(
      `Rolling Storm elements ${JSON.stringify(row.elements)} missing Arc`,
    );
  }
}

export function assertScorchMapsToSolar(rows: StaticCoverageRow[]): void {
  // Incandescent — spreads scorch
  const row = findRowByHash(rows, 4293542123);
  if (!row) {
    throw new Error("Expected Incandescent (4293542123) in coverage rows");
  }
  if (!row.verbsMatched.includes("Scorch")) {
    throw new Error(
      `Incandescent verbs ${JSON.stringify(row.verbsMatched)} missing Scorch`,
    );
  }
  if (!row.elements.includes("Solar")) {
    throw new Error(
      `Incandescent elements ${JSON.stringify(row.elements)} missing Solar`,
    );
  }
}

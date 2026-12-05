/**
 * Data-driven tag vocabulary + word-boundary matchers for the static
 * synergy coverage table. Case-insensitive aliases live here only.
 */

import {
  resolveVerbSubType,
  SYNERGY_VERB_ALIASES,
  SYNERGY_VERB_NAMES,
} from "@/data/synergyVerbs";
import { SYNERGY_ELEMENTS } from "@/data/synergyElements";

export type TagColumn =
  | "verbs"
  | "elements"
  | "resources"
  | "abilities"
  | "weapons"
  | "weapon_types"
  | "stats"
  | "origin_traits"
  | "champions"
  | "conditions";

export type TagHit = {
  column: TagColumn;
  tag: string;
  /** Origin-trait hash when column === origin_traits */
  hash?: number;
};

export type OriginTraitRef = { name: string; hash: number };

/** Debuff-status verbs expanded from the group term "elemental debuff". */
export const ELEMENTAL_DEBUFF_VERBS = [
  "Jolt",
  "Blind",
  "Scorch",
  "Weaken",
  "Suppression",
  "Slow",
  "Freeze",
  "Sever",
  "Unravel",
  "Volatile",
  "Exhaust",
] as const;

/** Elemental pickups expanded from the group term "Elemental pickup". */
export const ELEMENTAL_PICKUPS = [
  "Void Breach",
  "Firesprite",
  "Ionic Trace",
  "Tangle",
  "Stasis Shard",
] as const;

export const ARMOR_STAT_NAMES = [
  "Health",
  "Melee",
  "Grenade",
  "Super",
  "Class",
  "Weapons",
] as const;

export const WEAPON_TYPE_NAMES = [
  "Auto Rifle",
  "Pulse Rifle",
  "Scout Rifle",
  "Hand Cannon",
  "Submachine Gun",
  "Sidearm",
  "Bow",
  "Shotgun",
  "Sniper Rifle",
  "Fusion Rifle",
  "Linear Fusion Rifle",
  "Rocket Launcher",
  "Grenade Launcher",
  "Machine Gun",
  "Sword",
  "Glaive",
  "Trace Rifle",
] as const;

export const CONDITION_TAG_NAMES = [
  "Final blow",
  "Precision",
  "Rapid final blows",
  "Sustained damage",
  "Airborne",
  "Sprinting",
  "Critically wounded",
  "Surrounded",
  "Powerful combatants",
  "Combatant shields",
  "Hip-fire",
  "Stowed",
  "Heavy attack",
  "Light attack",
  "Charged melee",
] as const;

const ELEMENT_ALIASES: Readonly<Record<string, string>> = {
  Kinetic: "Kinetic",
  Solar: "Solar",
  Arc: "Arc",
  Void: "Void",
  Stasis: "Stasis",
  Strand: "Strand",
  Prismatic: "Prismatic",
};

const RESOURCE_TERMS: readonly { canonical: string; aliases: string[] }[] = [
  { canonical: "Orb of Power", aliases: ["Orb of Power", "Orbs of Power"] },
  { canonical: "Armor Charge", aliases: ["Armor Charge"] },
  { canonical: "Primary ammo", aliases: ["Primary ammo", "Primary Ammo"] },
  { canonical: "Special ammo", aliases: ["Special ammo", "Special Ammo"] },
  { canonical: "Heavy ammo", aliases: ["Heavy ammo", "Heavy Ammo"] },
  {
    canonical: "ammo brick",
    aliases: [
      "ammo brick",
      "bricks of Special ammo",
      "bricks of Heavy ammo",
      "bricks of Primary ammo",
      "smaller bricks",
    ],
  },
  {
    canonical: "ammo meter",
    aliases: [
      "ammo meter",
      "Special ammo meter",
      "Heavy ammo meter",
      "Primary ammo meter",
    ],
  },
  { canonical: "ammo generation", aliases: ["ammo generation"] },
  { canonical: "Heal", aliases: ["Heal", "Heals", "Healing"] },
  { canonical: "Restoration", aliases: ["Restoration"] },
  { canonical: "Ability energy", aliases: ["Ability energy", "ability energy"] },
  { canonical: "Grenade energy", aliases: ["Grenade energy", "grenade energy"] },
  { canonical: "Melee energy", aliases: ["Melee energy", "melee energy"] },
  {
    canonical: "Class ability energy",
    aliases: ["Class ability energy", "class ability energy"],
  },
  ...ELEMENTAL_PICKUPS.map((p) => ({ canonical: p, aliases: [p, `${p}s`] })),
];

const ABILITY_TERMS: readonly { canonical: string; aliases: string[] }[] = [
  { canonical: "grenade", aliases: ["grenade", "grenades"] },
  { canonical: "melee", aliases: ["melee", "melees"] },
  {
    canonical: "super",
    aliases: [
      "your Super",
      "Super energy",
      "Super final blow",
      "Super final blows",
      "cast your Super",
      "supers",
      "[Super]",
    ],
  },
  {
    canonical: "class ability",
    aliases: [
      "class ability",
      "class abilities",
      "Rift",
      "Dodge",
      "air dodge",
      "Air dodge",
      "Barricade",
    ],
  },
  {
    canonical: "finisher",
    aliases: ["finisher", "finishers", "finisher final blows"],
  },
];

const WEAPON_HOOK_TERMS: readonly { canonical: string; aliases: string[] }[] = [
  {
    canonical: "weapon damage",
    aliases: [
      "weapon damage",
      "bonus damage",
      "increased damage",
      "damage to weapons",
    ],
  },
  {
    canonical: "reload",
    aliases: ["reload", "reload speed", "reloading", "Reloading"],
  },
  {
    canonical: "handling",
    aliases: [
      "handling",
      "aim assist",
      "movement while aiming",
      "aiming down sights",
      "aim down sights",
      "Aim Down Sights",
      "[Aim Down Sights]",
    ],
  },
  { canonical: "range", aliases: ["range", "increased range"] },
  { canonical: "flinch", aliases: ["flinch", "incoming flinch"] },
  { canonical: "stability", aliases: ["stability"] },
  { canonical: "aim assist", aliases: ["aim assist"] },
  {
    canonical: "weapon final blows",
    aliases: [
      "weapon final blows",
      "weapon final blow",
      "Void weapon final blows",
      "Strand weapon final blows",
      "Solar weapon final blows",
      "Arc weapon final blows",
      "Stasis weapon final blows",
      "Kinetic weapon final blows",
    ],
  },
  {
    canonical: "Heat weapons",
    aliases: [
      "Heat weapons",
      "Heat weapon",
      "overheat",
      "overheats",
      "overheated",
      "overheating",
      "vent speed",
      "vent or reload speed",
      "heatsink",
      "heatsinks",
      "low heat",
    ],
  },
  {
    canonical: "Primary ammo weapons",
    aliases: ["Primary ammo weapons", "Primary ammo weapon"],
  },
  {
    canonical: "Special ammo weapons",
    aliases: ["Special ammo weapons", "Special ammo weapon"],
  },
  {
    canonical: "Heavy ammo weapons",
    aliases: ["Heavy ammo weapons", "Heavy ammo weapon"],
  },
];

const CHAMPION_TERMS: readonly { canonical: string; aliases: string[] }[] = [
  {
    canonical: "Barrier",
    aliases: [
      "Barrier",
      "Anti-Barrier",
      "Barrier Champion",
      "Barrier Champions",
    ],
  },
  {
    canonical: "Overload",
    aliases: ["Overload", "Overload Champion", "Overload Champions"],
  },
  {
    canonical: "Unstoppable",
    aliases: [
      "Unstoppable",
      "Unstoppable Champion",
      "Unstoppable Champions",
    ],
  },
  {
    canonical: "stun",
    aliases: ["stun", "stuns", "stunned", "stunning"],
  },
  {
    canonical: "anti-champion",
    aliases: ["anti-champion", "anti-champions", "anti champion"],
  },
  {
    canonical: "champions",
    aliases: ["champions", "champion"],
  },
];

const CONDITION_TERMS: readonly { canonical: string; aliases: string[] }[] = [
  {
    canonical: "Final blow",
    aliases: [
      "final blow",
      "final blows",
      "defeating",
      "defeating a target",
      "defeating targets",
      "defeating combatants",
      "defeat a target",
      "defeats a target",
      "defeated",
    ],
  },
  {
    canonical: "Precision",
    aliases: [
      "precision",
      "precision hits",
      "precision hit",
      "precision final blows",
      "precision final blow",
    ],
  },
  {
    canonical: "Rapid final blows",
    aliases: ["rapid final blows", "rapid final blow"],
  },
  {
    canonical: "Sustained damage",
    aliases: [
      "sustained damage",
      "sustained fire",
      "dealing sustained damage",
    ],
  },
  {
    canonical: "Airborne",
    aliases: ["while airborne", "airborne", "from the air"],
  },
  {
    canonical: "Sprinting",
    aliases: ["sprinting", "sprint", "after sprinting"],
  },
  {
    canonical: "Critically wounded",
    aliases: ["critically wounded", "critical health", "when wounded"],
  },
  {
    canonical: "Surrounded",
    aliases: ["surrounded"],
  },
  {
    canonical: "Powerful combatants",
    aliases: ["powerful combatants", "powerful combatant"],
  },
  {
    canonical: "Combatant shields",
    aliases: [
      "combatant shields",
      "combatant shield",
      "breaking a combatant's shield",
    ],
  },
  {
    canonical: "Hip-fire",
    aliases: ["hip-fire", "hip fire", "hipfire"],
  },
  {
    canonical: "Stowed",
    aliases: ["stowed", "when stowed", "weapon is stowed"],
  },
  {
    canonical: "Heavy attack",
    aliases: ["Heavy attack", "heavy attack", "[Heavy Attack]"],
  },
  {
    canonical: "Light attack",
    aliases: ["Light attack", "light attack", "[Light Attack]"],
  },
  {
    canonical: "Charged melee",
    aliases: [
      "charged melee",
      "powered melee",
      "charged with your melee",
    ],
  },
];

const VERB_INFLECTIONS: readonly { canonical: string; forms: string[] }[] = [
  {
    canonical: "Suppression",
    forms: ["suppress", "suppresses", "suppressed", "suppressing"],
  },
  { canonical: "Jolt", forms: ["jolts", "jolted", "jolting"] },
  { canonical: "Scorch", forms: ["scorches", "scorched", "scorching"] },
  {
    canonical: "Freeze",
    forms: ["freezes", "froze", "frozen", "freezing"],
  },
  {
    canonical: "Weaken",
    forms: ["weakens", "weakened", "weakening"],
  },
  { canonical: "Blind", forms: ["blinds", "blinded", "blinding"] },
  { canonical: "Slow", forms: ["slows", "slowed", "slowing"] },
  {
    canonical: "Sever",
    forms: ["severs", "severed", "severing"],
  },
  {
    canonical: "Unravel",
    forms: ["unravels", "unraveled", "unravelling", "unraveling"],
  },
  {
    canonical: "Shatter",
    forms: ["shatters", "shattered", "shattering"],
  },
  {
    canonical: "Suspend",
    forms: ["suspends", "suspended", "suspending"],
  },
  { canonical: "Volatile", forms: ["volatiles"] },
  {
    canonical: "Ignition",
    forms: ["ignite", "ignites", "ignited", "igniting", "ignitions"],
  },
  {
    canonical: "Devour",
    forms: ["devours", "devoured", "devouring"],
  },
  { canonical: "Cure", forms: ["cures", "cured", "curing"] },
  {
    canonical: "Exhaust",
    forms: ["exhausts", "exhausted", "exhausting"],
  },
  {
    canonical: "Amplified",
    forms: ["amplify", "amplifies", "amplifying"],
  },
  {
    canonical: "Sliding",
    forms: ["slide", "slides", "slid", "sliding"],
  },
  {
    canonical: "Invisibility",
    forms: ["invisible"],
  },
];

/** Phrases blanked before verb / condition / heat / slide matching. */
const MASK_PHRASES = [
  "scorched earth",
  "woven needles",
  "woven blades",
  "slide distance",
  "airborne effectiveness",
  "lightly vented",
  "vented barrel",
] as const;

const MATCHING_ELEMENT_ALIASES = [
  "same damage type",
  "same element",
  "matching damage type",
  "matching element",
  "weapons of the same element",
  "of the same element",
];

function escapeRegExp(value: string): string {
  return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function wordBoundaryMatch(text: string, phrase: string): boolean {
  const pattern = new RegExp(`\\b${escapeRegExp(phrase)}\\b`, "i");
  return pattern.test(text);
}

/** Blank construct-list sentences ("Constructs include …"). */
function maskConstructLists(text: string): string {
  return text.replace(/constructs include[^.!?\n]*/gi, " ");
}

function maskFalseFriendPhrases(text: string): string {
  let out = maskConstructLists(text);
  for (const phrase of MASK_PHRASES) {
    out = out.replace(new RegExp(escapeRegExp(phrase), "gi"), " ");
  }
  return out;
}

function dedupeHits(hits: TagHit[]): TagHit[] {
  const seen = new Set<string>();
  const out: TagHit[] = [];
  for (const h of hits) {
    const key = `${h.column}:${h.tag}:${h.hash ?? ""}`;
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(h);
  }
  return out;
}

function pushHit(out: TagHit[], column: TagColumn, tag: string, hash?: number) {
  out.push(hash != null ? { column, tag, hash } : { column, tag });
}

function expandGroupTerms(text: string, out: TagHit[]): void {
  if (
    wordBoundaryMatch(text, "elemental debuff") ||
    wordBoundaryMatch(text, "elemental debuffs")
  ) {
    for (const v of ELEMENTAL_DEBUFF_VERBS) pushHit(out, "verbs", v);
    for (const el of SYNERGY_ELEMENTS) {
      if (el === "Kinetic") continue;
      pushHit(out, "elements", el);
    }
  }

  if (
    wordBoundaryMatch(text, "Elemental pickup") ||
    wordBoundaryMatch(text, "Elemental pickups") ||
    wordBoundaryMatch(text, "elemental pickup") ||
    wordBoundaryMatch(text, "elemental pickups")
  ) {
    for (const p of ELEMENTAL_PICKUPS) pushHit(out, "resources", p);
    for (const el of SYNERGY_ELEMENTS) {
      if (el === "Kinetic" || el === "Prismatic") continue;
      pushHit(out, "elements", el);
    }
  }
}

function matchCuratedVerbs(text: string, out: TagHit[]): void {
  const masked = maskFalseFriendPhrases(text);
  for (const verbName of SYNERGY_VERB_NAMES) {
    if (wordBoundaryMatch(masked, verbName)) {
      const canonical = resolveVerbSubType(verbName);
      if (canonical) pushHit(out, "verbs", canonical);
    }
  }
  for (const [alias, canonical] of Object.entries(SYNERGY_VERB_ALIASES)) {
    if (wordBoundaryMatch(masked, alias)) pushHit(out, "verbs", canonical);
  }
}

function matchVerbInflections(text: string, out: TagHit[]): void {
  const masked = maskFalseFriendPhrases(text);
  for (const entry of VERB_INFLECTIONS) {
    for (const form of entry.forms) {
      if (wordBoundaryMatch(masked, form)) {
        pushHit(out, "verbs", entry.canonical);
        break;
      }
    }
  }
  // "become invisible" / "makes you invisible" covered by invisible inflection.
  if (/\bbecome\s+invisible\b/i.test(masked)) {
    pushHit(out, "verbs", "Invisibility");
  }
}

function matchElementsDirect(text: string, out: TagHit[]): void {
  for (const [alias, canonical] of Object.entries(ELEMENT_ALIASES)) {
    if (wordBoundaryMatch(text, alias)) pushHit(out, "elements", canonical);
  }
  for (const phrase of MATCHING_ELEMENT_ALIASES) {
    if (
      wordBoundaryMatch(text, phrase) ||
      new RegExp(escapeRegExp(phrase), "i").test(text)
    ) {
      pushHit(out, "elements", "matching-element");
    }
  }
}

function aliasMatches(text: string, alias: string): boolean {
  // Bracket UI tokens like [Super] / [Light Attack] need literal match.
  if (alias.includes("[")) {
    return new RegExp(escapeRegExp(alias), "i").test(text);
  }
  if (wordBoundaryMatch(text, alias)) return true;
  if (alias.includes(" ") && new RegExp(escapeRegExp(alias), "i").test(text)) {
    return true;
  }
  return false;
}

function matchTermList(
  text: string,
  terms: readonly { canonical: string; aliases: string[] }[],
  column: TagColumn,
  out: TagHit[],
): void {
  for (const term of terms) {
    for (const alias of term.aliases) {
      if (aliasMatches(text, alias)) {
        pushHit(out, column, term.canonical);
        break;
      }
    }
  }
}

/** Class-ability aliases with construct-list Barricade exclusion. */
function matchAbilities(text: string, out: TagHit[]): void {
  const masked = maskFalseFriendPhrases(text);
  matchTermList(masked, ABILITY_TERMS, "abilities", out);
}

/** Heat / weapon hooks; bare vent/vented stay untagged via mask + no alias. */
function matchWeapons(text: string, out: TagHit[]): void {
  const masked = maskFalseFriendPhrases(text);
  matchTermList(masked, WEAPON_HOOK_TERMS, "weapons", out);
}

function matchWeaponTypes(text: string, out: TagHit[]): void {
  const ordered = [...WEAPON_TYPE_NAMES].sort((a, b) => b.length - a.length);
  let haystack = text;
  for (const type of ordered) {
    const pattern = new RegExp(`\\b${escapeRegExp(type)}s?\\b`, "i");
    if (pattern.test(haystack)) {
      pushHit(out, "weapon_types", type);
      haystack = haystack.replace(pattern, " ");
    }
  }
}

function matchConditions(text: string, out: TagHit[]): void {
  const masked = maskFalseFriendPhrases(text);
  // Longest-first so "Rapid final blows" wins before bare "Final blow".
  const ordered = [...CONDITION_TERMS].sort(
    (a, b) =>
      Math.max(...b.aliases.map((x) => x.length)) -
      Math.max(...a.aliases.map((x) => x.length)),
  );
  matchTermList(masked, ordered, "conditions", out);
}

function matchStats(text: string, out: TagHit[]): void {
  for (const stat of ARMOR_STAT_NAMES) {
    if (new RegExp(`\\+\\d+\\s+${escapeRegExp(stat)}\\b`, "i").test(text)) {
      pushHit(out, "stats", stat);
    }
  }
  const statsPhrase =
    /\b((?:weapon|grenade|melee|super|class|health)s?(?:\s+and\s+(?:weapon|grenade|melee|super|class|health)s?)*)\s+stats?\b/gi;
  let m: RegExpExecArray | null;
  while ((m = statsPhrase.exec(text))) {
    const chunk = m[1].toLowerCase();
    if (/\bweapons?\b/.test(chunk)) pushHit(out, "stats", "Weapons");
    if (/\bgrenades?\b/.test(chunk)) pushHit(out, "stats", "Grenade");
    if (/\bmelees?\b/.test(chunk)) pushHit(out, "stats", "Melee");
    if (/\bsupers?\b/.test(chunk)) pushHit(out, "stats", "Super");
    if (/\bclass\b/.test(chunk)) pushHit(out, "stats", "Class");
    if (/\bhealth\b/.test(chunk)) pushHit(out, "stats", "Health");
  }
}

function matchOriginTraits(
  text: string,
  originTraits: OriginTraitRef[],
  out: TagHit[],
): void {
  for (const trait of originTraits) {
    const name = trait.name.trim();
    if (!name) continue;
    const forms = [name, `${name} Origin Trait`, `${name} origin trait`];
    for (const form of forms) {
      if (new RegExp(`\\b${escapeRegExp(form)}\\b`, "i").test(text)) {
        pushHit(out, "origin_traits", trait.name, trait.hash);
        break;
      }
    }
  }
}

/**
 * Collect all tag hits for a description (and optional item name for
 * weapon_types / champions). Verbs from curated glossary + inflections;
 * group terms expand; origin traits resolved against the provided catalog.
 */
export function matchCoverageTags(
  description: string,
  originTraits: OriginTraitRef[] = [],
  itemName = "",
): TagHit[] {
  const text = description ?? "";
  if (!text.trim() && !itemName.trim()) return [];
  const out: TagHit[] = [];
  const nameAndDesc = [itemName, text].filter((s) => s.trim()).join("\n");

  const masked = maskFalseFriendPhrases(text);
  expandGroupTerms(text, out);
  matchCuratedVerbs(text, out);
  matchVerbInflections(text, out);
  // Mask construct lists so "Stasis crystals" in "Constructs include…" do not imply Stasis.
  matchElementsDirect(masked, out);
  matchTermList(masked, RESOURCE_TERMS, "resources", out);
  matchAbilities(text, out);
  // Name included so heatsink barrels (Ionized Heatsink) tag Heat weapons.
  matchWeapons(nameAndDesc, out);
  matchWeaponTypes(nameAndDesc, out);
  matchTermList(nameAndDesc, CHAMPION_TERMS, "champions", out);
  matchConditions(text, out);
  matchStats(text, out);
  matchOriginTraits(text, originTraits, out);

  return dedupeHits(out);
}

/** Producer / apply cues (Daniel: Applying counts). */
const PRODUCER_CUE_RE =
  /\b(?:creates?|creating|grants?|granting|applies?|applying|apply|spawns?|spawning|causes?|causing|spreads?|spreading|inflicts?|inflicting|generates?|generating|gains?|gaining|gives?|giving|provides?|providing|adds?|adding|builds?|building|triggers?|triggering|fills?|filling|become|becomes|becoming|makes?\s+you|picking\s+up|pick\s+up|suppresses?|suppressing)\b/i;

const REACTIVE_CUE_RE =
  /\b(?:while|when|after|against|vs\.?|versus|benefiting\s+from|bonus(?:es)?\s+(?:to|against|from)|damage\s+to)\b/i;

const INVESTMENT_STAT_RE = /^\s*\+\d+\s+\w+/i;

export type CoverageGrade = "strong" | "weak" | "none";

export function gradeFromTags(
  description: string,
  hits: TagHit[],
): CoverageGrade {
  if (hits.length === 0) return "none";
  if (INVESTMENT_STAT_RE.test(description.trim())) return "strong";
  if (PRODUCER_CUE_RE.test(description)) return "strong";
  if (REACTIVE_CUE_RE.test(description)) return "weak";
  return "weak";
}

export function hitsByColumn(hits: TagHit[]): Record<TagColumn, string[]> {
  const empty = (): string[] => [];
  const out: Record<TagColumn, string[]> = {
    verbs: empty(),
    elements: empty(),
    resources: empty(),
    abilities: empty(),
    weapons: empty(),
    weapon_types: empty(),
    stats: empty(),
    origin_traits: empty(),
    champions: empty(),
    conditions: empty(),
  };
  for (const h of hits) {
    const label =
      h.column === "origin_traits" && h.hash != null
        ? `${h.tag}#${h.hash}`
        : h.tag;
    if (!out[h.column].includes(label)) out[h.column].push(label);
  }
  for (const col of Object.keys(out) as TagColumn[]) {
    out[col].sort((a, b) => a.localeCompare(b));
  }
  return out;
}

export function isDeprecatedDescription(description: string): boolean {
  return /has been deprecated and no longer functions/i.test(description);
}

/**
 * Anti-Barrier / Overload / Unstoppable <weapon> champion mods
 * (artifact perk names like "Anti-Barrier Hand Cannon").
 * These stay excluded from the table; other champion hooks are tagged.
 */
export function isChampionWeaponMod(name: string, description: string): boolean {
  const n = name.trim();
  if (
    /^(Anti-Barrier|Overload|Unstoppable)\b/i.test(n) &&
    WEAPON_TYPE_NAMES.some((t) => new RegExp(escapeRegExp(t), "i").test(n))
  ) {
    return true;
  }
  if (
    /^(Anti-Barrier|Overload|Unstoppable)\b/i.test(n) &&
    /\b(Bow|Crossbow)/i.test(n)
  ) {
    return true;
  }
  void description;
  return false;
}

/** Replace em/en dashes so Excel / plain viewers show clean ASCII. */
export function sanitizeCoverageItemName(name: string): string {
  return name
    .replace(/\s*[\u2014\u2013]\s*/g, " - ")
    .replace(/ {2,}/g, " ")
    .trim();
}

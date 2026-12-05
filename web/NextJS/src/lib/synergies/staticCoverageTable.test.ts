import { describe, expect, it } from "vitest";

import {
  assertBoltChargeMapsToArc,
  assertCoverageComplete,
  assertScorchMapsToSolar,
  assertVerbsMapCleanly,
  buildStaticCoverageRow,
  buildStaticCoverageRows,
  collectStaticCoverageSources,
  elementsForVerbs,
  formatStaticCoverageCsv,
  sanitizeCoverageItemName,
  UTF8_BOM,
  type StaticCoverageEntityStores,
} from "./staticCoverageTable";
import {
  ELEMENTAL_DEBUFF_VERBS,
  ELEMENTAL_PICKUPS,
  gradeFromTags,
  matchCoverageTags,
} from "./staticCoverageTags";

const SUROS_ORIGIN = { name: "Suros Synergy", hash: 4008116374 };

describe("matchCoverageTags basics", () => {
  it("word-boundary matches curated Bolt Charge verb", () => {
    const hits = matchCoverageTags("Final blows grant Bolt Charge.");
    expect(hits.some((h) => h.column === "verbs" && h.tag === "Bolt Charge")).toBe(
      true,
    );
  });

  it("maps Scorch and implies nothing until row merge", () => {
    const verbs = matchCoverageTags(
      "Defeating a target spreads scorch to those nearby.",
    )
      .filter((h) => h.column === "verbs")
      .map((h) => h.tag);
    expect(verbs).toEqual(["Scorch"]);
  });

  it("resolves Suppress alias into Suppression verb tag", () => {
    const verbs = matchCoverageTags("This will Suppress the target.")
      .filter((h) => h.column === "verbs")
      .map((h) => h.tag);
    expect(verbs).toEqual(["Suppression"]);
  });

  it("does not tag scorched-earth substring as Scorch verb", () => {
    const verbs = matchCoverageTags("The scorched earth policy")
      .filter((h) => h.column === "verbs")
      .map((h) => h.tag);
    expect(verbs).toEqual([]);
  });
});

describe("elementsForVerbs / assertVerbsMapCleanly", () => {
  it("maps Bolt Charge → Arc and Scorch → Solar", () => {
    expect(elementsForVerbs(["Bolt Charge"])).toEqual(["Arc"]);
    expect(elementsForVerbs(["Scorch"])).toEqual(["Solar"]);
  });

  it("allows agnostic Armor Charge with empty implied elements", () => {
    expect(() => assertVerbsMapCleanly(["Armor Charge"])).not.toThrow();
    expect(elementsForVerbs(["Armor Charge"])).toEqual([]);
  });

  it("rejects unknown verb strings", () => {
    expect(() => assertVerbsMapCleanly(["NotARealVerb"])).toThrow(
      /does not resolve/,
    );
  });
});

describe("gradeFromTags", () => {
  it("returns none when there are zero tag hits", () => {
    expect(gradeFromTags("Increases mobility.", [])).toBe("none");
  });

  it("returns strong when description grants a tagged resource", () => {
    const hits = matchCoverageTags("Final blows create an Orb of Power.");
    expect(gradeFromTags("Final blows create an Orb of Power.", hits)).toBe(
      "strong",
    );
  });

  it("returns weak for while-amplified without producer of Amplified", () => {
    const text =
      "While amplified, ammo is gradually transferred from reserves to the magazine.";
    const hits = matchCoverageTags(text);
    expect(gradeFromTags(text, hits)).toBe("weak");
  });

  it("treats Applying as a producer cue", () => {
    const text =
      "Applying an elemental debuff to a target increases this weapon's reload speed.";
    const hits = matchCoverageTags(text);
    expect(gradeFromTags(text, hits)).toBe("strong");
  });
});

describe("Daniel flagged rows", () => {
  it("1 Void/Strand Dual Siphon tags Void+Strand, Orb, weapon hook, strong", () => {
    const row = buildStaticCoverageRow({
      category: "armor-mod",
      name: "Void/Strand Dual Siphon",
      hash: 110793779,
      source: "entities/mods",
      description:
        "Rapid Void weapon final blows create an Orb of Power. Rapid Strand weapon final blows create Orbs of Power.",
    });
    expect(row.elements.sort()).toEqual(["Strand", "Void"].sort());
    expect(row.resources).toEqual(["Orb of Power"]);
    expect(row.weapons).toContain("weapon final blows");
    expect(row.grade).toBe("strong");
    expect(row.grade === "none").toBe(false);
  });

  it("2 Special Ammo Scout tags Special ammo and grades strong", () => {
    const row = buildStaticCoverageRow({
      category: "armor-mod",
      name: "Special Ammo Scout",
      hash: 25154119,
      source: "entities/mods",
      description:
        "When you fill your Special ammo meter, it also creates smaller bricks of Special ammo for your allies.",
    });
    expect(row.resources).toEqual(
      expect.arrayContaining(["Special ammo", "ammo meter"]),
    );
    expect(["strong"]).toContain(row.grade);
    expect(row.resources.includes("Heavy ammo")).toBe(false);
  });

  it("3 Super Mod tags Super stat and is not none", () => {
    const row = buildStaticCoverageRow({
      category: "armor-mod",
      name: "Super Mod",
      hash: 2724608735,
      source: "entities/mods",
      description: "+10 Super ▲",
    });
    expect(row.stats).toEqual(["Super"]);
    expect(row.grade).not.toBe("none");
    expect(row.abilities).toEqual([]);
  });

  it("4 Elemental Overdrive expands pickups, elements, matching-element, weapon damage", () => {
    const row = buildStaticCoverageRow({
      category: "artifact-perk",
      name: "Elemental Overdrive",
      hash: 2659604390,
      source: "entities/artifacts",
      description:
        "Picking up an Elemental pickup or Tangle grants increased damage to weapons of the same element.",
    });
    expect(ELEMENTAL_PICKUPS.every((p) => row.resources.includes(p))).toBe(
      true,
    );
    expect(row.elements.includes("matching-element")).toBe(true);
    expect(
      ["Arc", "Solar", "Void", "Stasis", "Strand"].every((e) =>
        row.elements.includes(e),
      ),
    ).toBe(true);
    expect(row.weapons.includes("weapon damage")).toBe(true);
    expect(["strong", "weak", "none"].indexOf(row.grade)).toBe(0);
  });

  it("5 Loose Change expands elemental debuff + elements and weapon reload/handling", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Loose Change",
      hash: 1119449540,
      source: "entities/weapon-perks",
      description:
        "Applying an elemental debuff to a target increases this weapon's reload speed, aim assist, and movement while aiming down sights for a short duration.",
    });
    expect(ELEMENTAL_DEBUFF_VERBS.every((v) => row.verbs.includes(v))).toBe(
      true,
    );
    expect(
      ["Arc", "Solar", "Void", "Stasis", "Strand"].every((e) =>
        row.elements.includes(e),
      ),
    ).toBe(true);
    expect(row.weapons.includes("reload")).toBe(true);
    expect(row.weapons.includes("handling")).toBe(true);
    expect(row.grade === "strong").toBe(true);
    expect(row.grade === "weak").toBe(false);
  });

  it("6 Golden Tricorn tags grenade+melee, matching-element, weapon damage", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Golden Tricorn",
      hash: 2610012052,
      source: "entities/weapon-perks",
      description:
        "Final blows with this weapon grant bonus damage. While this buff is active, grenade or melee kills of the same damage type greatly increase its damage and duration.",
    });
    expect(row.abilities.sort()).toEqual(["grenade", "melee"].sort());
    expect(row.elements).toEqual(["matching-element"]);
    expect(row.weapons).toEqual(expect.arrayContaining(["weapon damage"]));
    expect(row.grade).toMatch(/^strong$/);
    expect(row.abilities.includes("super")).toBe(false);
    expect(row.stats).toEqual([]);
  });

  it("7 Wild Anthem 4pc Suros Harmony tags SUROS Synergy origin + reload/handling/range/flinch", () => {
    const row = buildStaticCoverageRow(
      {
        category: "set-bonus",
        name: "Wild Anthem 4pc - Suros Harmony",
        hash: 2258577662,
        source: "entities/set-bonuses",
        description:
          "Reloading a weapon grants it a bonus to handling and reduces incoming flinch for a short time. Weapons with the SUROS Synergy Origin Trait are granted increased range instead.",
      },
      [SUROS_ORIGIN],
    );
    expect(row.originTraits).toEqual(["Suros Synergy#4008116374"]);
    expect(
      ["reload", "handling", "flinch", "range"].every((w) =>
        row.weapons.includes(w),
      ),
    ).toBe(true);
    expect(["strong"]).toEqual([row.grade]);
    expect(row.originTraits[0]?.endsWith("#4008116374")).toBe(true);
  });

  it("8 Thriving Survivor 4pc Room Clearing tags Heat/Primary ammo weapons, stats, ammo gen, damage", () => {
    const row = buildStaticCoverageRow({
      category: "set-bonus",
      name: "Thriving Survivor 4pc - Room Clearing",
      hash: 2151917545,
      source: "entities/set-bonuses",
      description:
        "Multiple final blows with Heat weapons or Primary ammo weapons grant bonuses to weapon and grenade stats and increased ammo generation for Heat weapons and Primary ammo weapons.",
    });
    expect(row.weapons.includes("Heat weapons")).toBe(true);
    expect(row.weapons.includes("Primary ammo weapons")).toBe(true);
    expect(row.stats.sort()).toEqual(["Grenade", "Weapons"].sort());
    expect(row.resources.includes("ammo generation")).toBe(true);
    expect(["none", "weak"].includes(row.grade)).toBe(false);
    expect(row.weapons.includes("Heavy ammo weapons")).toBe(false);
    expect(row.name.includes("\u2014")).toBe(false);
  });

  it("9 Suppressing Glaive tags Suppression verb via inflection and Glaive weapon_type", () => {
    const row = buildStaticCoverageRow({
      category: "artifact-perk",
      name: "Suppressing Glaive",
      hash: 4232817858,
      source: "entities/artifacts",
      description:
        "Damaging combatants with your Glaive suppresses them, preventing them from using abilities for a short time.",
    });
    expect(row.verbs).toEqual(["Suppression"]);
    expect(row.weaponTypes).toEqual(["Glaive"]);
    expect(row.weapons.includes("Glaive")).toBe(false);
    expect(row.grade.startsWith("str")).toBe(true);
    expect(row.elements.includes("Void")).toBe(true);
  });
});

describe("Round 2 columns", () => {
  it("tags finisher in abilities and rejects bare weapons column for it", () => {
    const row = buildStaticCoverageRow({
      category: "armor-mod",
      name: "Finisher Mod",
      hash: 9001,
      source: "entities/mods",
      description: "Finisher final blows create an Orb of Power.",
    });
    expect(row.abilities).toEqual(["finisher"]);
    expect(row.resources).toContain("Orb of Power");
    expect(row.abilities).not.toContain("super");
  });

  it("puts Pulse Rifle in weapon_types not weapons", () => {
    const row = buildStaticCoverageRow({
      category: "weapon-perk",
      name: "Pulse Demo",
      hash: 9002,
      source: "entities/weapon-perks",
      description: "Final blows with this Pulse Rifle grant bonus damage.",
    });
    expect(row.weaponTypes).toEqual(["Pulse Rifle"]);
    expect(row.weapons.some((w) => w === "weapon damage")).toBe(true);
    expect(row.weapons.includes("Pulse Rifle")).toBe(false);
  });

  it("tags champions Barrier/stun without promoting dropped weapon mods", () => {
    const row = buildStaticCoverageRow({
      category: "artifact-perk",
      name: "Champion Disruptor",
      hash: 9003,
      source: "entities/artifacts",
      description: "Your abilities stun Barrier Champions.",
    });
    expect(row.champions.sort()).toEqual(
      ["Barrier", "champions", "stun"].sort(),
    );
    expect(row.champions.includes("Overload")).toBe(false);
  });

  it("matches frozen inflection to Freeze without matching frost-as-freeze alone", () => {
    const hits = matchCoverageTags("Targets frozen by this weapon shatter.");
    const verbs = hits.filter((h) => h.column === "verbs").map((h) => h.tag);
    expect(verbs.includes("Freeze")).toBe(true);
    expect(verbs.includes("Shatter")).toBe(true);
    expect(verbs.includes("Frost Armor")).toBe(false);
  });
});

describe("CSV encoding", () => {
  it("prefixes UTF-8 BOM for Excel", () => {
    const csv = formatStaticCoverageCsv([
      buildStaticCoverageRow({
        category: "armor-mod",
        name: "Super Mod",
        hash: 2724608735,
        source: "entities/mods",
        description: "+10 Super ▲",
      }),
    ]);
    expect(csv.startsWith(UTF8_BOM)).toBe(true);
    expect(csv).toContain("▲");
  });

  it("writes BOM as first three bytes and strips em-dash from item_name", () => {
    const row = buildStaticCoverageRow({
      category: "set-bonus",
      name: "Thriving Survivor 4pc \u2014 Room Clearing",
      hash: 2151917545,
      source: "entities/set-bonuses",
      description:
        "Multiple final blows with Heat weapons or Primary ammo weapons grant bonuses to weapon and grenade stats.",
    });
    expect(sanitizeCoverageItemName("a\u2014b")).toBe("a - b");
    expect(row.name).toBe("Thriving Survivor 4pc - Room Clearing");
    const csv = formatStaticCoverageCsv([row]);
    const bytes = Buffer.from(csv, "utf8");
    expect(bytes[0]).toBe(0xef);
    expect(bytes[1]).toBe(0xbb);
    expect(bytes[2]).toBe(0xbf);
    expect(csv.includes("\u2014")).toBe(false);
    expect(csv).toContain("Thriving Survivor 4pc - Room Clearing");
  });
});

describe("collectStaticCoverageSources exclusions + abilities", () => {
  const stores: StaticCoverageEntityStores = {
    mods: [
      {
        hash: 10,
        name: "Mod A",
        searchName: "mod a",
        icon: null,
        description: "Grants Armor Charge.",
        slotCategory: "general",
        energyCost: 1,
      },
      {
        hash: 11,
        name: "Fallen Repurposing",
        searchName: "fallen",
        icon: null,
        description:
          "This mod has been deprecated and no longer functions. You may replace it with another mod.",
        slotCategory: "general",
        energyCost: 1,
      },
    ],
    artifacts: [
      {
        hash: 20,
        name: "Artifact",
        searchName: "artifact",
        icon: null,
        description: "",
        perks: [
          {
            hash: 21,
            name: "Art Perk",
            searchName: "art perk",
            icon: null,
            description: "Apply Jolt.",
            column: 0,
            row: 0,
          },
          {
            hash: 22,
            name: "Anti-Barrier Hand Cannon",
            searchName: "anti",
            icon: null,
            description: "Your equipped Hand Cannons stun Barrier Champions.",
            column: 0,
            row: 1,
          },
        ],
      },
    ],
    weaponPerks: [
      {
        hash: 3218042543,
        name: "Rolling Storm",
        searchName: "rolling storm",
        icon: null,
        description: "Final blows grant Bolt Charge.",
        plugTypeName: "Trait",
      },
      {
        hash: 4293542123,
        name: "Incandescent",
        searchName: "incandescent",
        icon: null,
        description: "Defeating a target spreads scorch to those nearby.",
        plugTypeName: "Trait",
      },
    ],
    originTraits: [
      {
        hash: 4008116374,
        name: "Suros Synergy",
        searchName: "suros synergy",
        icon: null,
        description: "Reloading grants bonus handling.",
      },
    ],
    setBonuses: [],
    exoticArmor: [],
    exoticWeapons: [],
    aspects: [],
    fragments: [],
    abilities: [
      {
        hash: 100,
        name: "Chaos Reach",
        searchName: "chaos reach",
        icon: null,
        description: "Unleashes a beam that applies Jolt on sustained damage.",
        kind: "super",
        classType: "Warlock",
        element: "Arc",
        subclassAffinities: ["Stormcaller"],
        verbs: ["Jolt"],
      },
    ],
  };

  it("drops deprecated and champion rows and keeps abilities", () => {
    const collected = collectStaticCoverageSources(stores);
    expect(collected.droppedDeprecated).toBe(1);
    expect(collected.droppedChampion).toBe(1);
    expect(collected.sources.some((s) => s.hash === 11)).toBe(false);
    expect(collected.sources.some((s) => s.hash === 22)).toBe(false);
    expect(collected.sources.some((s) => s.category === "ability")).toBe(true);
    const rows = buildStaticCoverageRows(
      collected.sources,
      collected.originTraits,
    );
    expect(() => assertCoverageComplete(collected.sources, rows)).not.toThrow();
    expect(() => assertBoltChargeMapsToArc(rows)).not.toThrow();
    expect(() => assertScorchMapsToSolar(rows)).not.toThrow();
  });
});

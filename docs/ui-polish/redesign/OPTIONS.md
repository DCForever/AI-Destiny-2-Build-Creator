# UI redesign options (DBD-37) — DO NOT MERGE

Static mockups only. Fixture data. Not wired into `lib/` routes. Daniel picks one
direction; shipping is a later branch.

**Approval:** Daniel approved the desk UI polish pass incl. 2–3 redesign options
per project 2026-12-05 11:03–11:04 AM PT (plan GREEN with conditions, Skeptic
2026-12-05 11:05). Daniel 2026-12-05 ~12:09 PM PT (relayed by CEO): start the
next lined-up item on its own branch off main.

**Purpose brief (judge against):** solo Windows daily driver — (1) browse/filter
~1,700 Warlock builds, (2) open build + DIM link, (3) optimize armor locally,
(4) browse catalog, (5) Bungie sign-in / inventory in Settings. Safety-critical
controls (Sign in, Apply, Sync, destructive confirms) stay visible and distinct.

Restyle input from unmerged polish audit (R1 dual-pane, R3 filter density, R4
Settings OAuth hierarchy, element ink).

---

## Option A — Dense power-user dual-pane

**Pitch.** Keep the Matte Flap light stage, but treat Builds and Catalog as
persistent **list + detail** workspaces: a searchable table/list with compact
filter chips on the left, and an always-open detail pane (DIM CTA, armor pool,
Optimize / Fill In / Apply gate) on the right. Settings puts **Sign in to
Bungie** first as a filled CTA with a visually distinct Sign out.

**Key tasks served**

| Change | Task |
| --- | --- |
| Dual-pane Builds table + sticky detail | 1 browse/filter, 2 open + DIM |
| Compact filter chips + search | 1 |
| Armor optimizer block beside list | 3 |
| Catalog list + detail (no card grid) | 4 |
| OAuth / Sync first in Settings | 5 |

**Tradeoffs.** Highest information density for 1,700 rows; less “browse by vibe.”
Requires dual-pane responsive collapse under ~900w (audit R1) if shipped. Feels
closer to today’s shell.

**Rough build size if picked:** **M** (shell layout + Builds/Catalog dual-pane
refactor; Settings hierarchy polish is S).

**Screenshots**

- [Builds (list + detail)](option-a/builds.png)
- [Catalog](option-a/catalog.png)
- [Settings](option-a/settings.png)

---

## Option B — Subclass gallery with Destiny element accents

**Pitch.** Dark charcoal gallery: Builds as a **card grid** with left-edge
subclass color rails and element filter chips (Solar / Void / Arc / Strand /
Stasis / Prismatic). Build detail opens as a full pane with an element gradient
header, accent-colored DIM CTA, and armor tiles. Catalog mirrors the gallery.
Settings still leads with a visible **Sign in to Bungie** (safety unchanged).

**Key tasks served**

| Change | Task |
| --- | --- |
| Element-colored gallery + filters | 1 browse by subclass |
| Hero detail + DIM accent CTA | 2 |
| Armor tiles with element rail | 3 |
| Catalog card gallery | 4 |
| OAuth / Sync first in Settings | 5 |

**Tradeoffs.** Stronger Destiny identity and scanning by element; fewer rows
visible per viewport than A’s table. Dark gallery diverges more from today’s
light Flap default. Card density may need virtualization at 1,700.

**Rough build size if picked:** **L** (new gallery chrome, dark face for main
tabs, detail hero, Catalog parity).

**Screenshots**

- [Builds gallery](option-b/builds.png)
- [Build detail](option-b/build-detail.png)
- [Catalog](option-b/catalog.png)
- [Settings](option-b/settings.png)

---

## Side-by-side

| | Option A | Option B |
| --- | --- | --- |
| Primary metaphor | Dense list + persistent detail | Subclass card gallery |
| Theme | Light Neutral stage | Dark charcoal + element ink |
| Browse ~1,700 | Table / filters | Cards + element chips |
| Build + DIM | Detail pane + Open DIM | Hero header + Open DIM loadout |
| Armor optimize | Inline section in detail | Accent-railed armor tiles |
| Catalog | List + detail | Card gallery |
| Settings / Sign in | Filled Sign in first | Same safety, dark chrome |
| Closer to today | Yes | No |
| If shipped | **M** | **L** |

## How screenshots were made

```bash
cd flutter/apps/windows_host
flutter test test/redesign_options/render_screenshots_test.dart --update-goldens
flutter test test/redesign_options/
```

Mockup widgets live under `flutter/apps/windows_host/test/redesign_options/`
(fixture-only; not imported by `lib/`).

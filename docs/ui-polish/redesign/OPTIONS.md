# UI redesign options (DBD-37) — DO NOT MERGE

Static mockups only. Fixture data. Not wired into `lib/` routes. Daniel picks one
direction; shipping is a later branch.

**Approval:** Daniel approved the desk UI polish pass incl. 2–3 redesign options
per project 2026-12-05 11:03–11:04 AM PT (plan GREEN with conditions, Skeptic
2026-12-05 11:05). Daniel 2026-12-05 ~12:09 PM PT (relayed by CEO): start the
next lined-up item on its own branch off main.

**Follow-ups (Daniel):**
- 12:54 PM: “The UI polish should be consistent across the app.”
- 12:57 PM: “I want both light and dark themes. I like the grids, but want another pass on the dark grid.”
- 1:00 PM PT: “I do like the current build grid esthetic, but the rest of the app is inconsistent with it.”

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

**Key tasks served:** (1)(2) dual-pane + DIM · (3) armor block · (4) catalog list · (5) OAuth first.

**Tradeoffs.** Highest density for 1,700 rows; less “browse by vibe.” Needs
dual-pane collapse under ~900w (audit R1).

**Rough build size if picked:** **M**

**Screenshots:** [Builds](option-a/builds.png) · [Catalog](option-a/catalog.png) · [Settings](option-a/settings.png)

---

## Option B — Subclass gallery with Destiny element accents

**Pitch.** Dark charcoal gallery: Builds as a **card grid** with left-edge
subclass color rails and element filter chips. Build detail opens with an
element gradient header and accent DIM CTA. Catalog mirrors the gallery.
Settings still leads with visible **Sign in to Bungie**.

**Tradeoffs.** Strong Destiny identity; fewer rows per viewport; diverges from
today’s Flap default (Daniel later preferred the *current* Builds grid look).

**Rough build size if picked:** **L**

**Screenshots:** [Builds](option-b/builds.png) · [Detail](option-b/build-detail.png) · [Catalog](option-b/catalog.png) · [Settings](option-b/settings.png)

---

## Option C — Extend the *current* Builds grid aesthetic (light + dark)

**Pitch.** Do **not** invent a new visual language. Tokens are extracted from the
live Builds mock grid (`builds_mock_loadout_card` + Matte Flap Ledger /
`FlapColorTokens`): square hairline cards, `surfaceRaised` fills, accent
selection border, Orbitron ALL-CAPS section labels, Inter body, JetBrains mono
metrics, warning-gold stat bars, pill status tags, set-piece squares. One token
set → light (Neutral stage) and dark (Neutral charcoal). Compact 4-col grid
(~156px) adds search + subclass chips, top-3 stats, set pieces, status — still
recognizably today’s Builds card. Detail / Catalog / Settings reuse the same
chrome so the app is consistent.

### Today’s inconsistency vs Builds grid

| Screen | What’s inconsistent today | What Option C changes |
| --- | --- | --- |
| **Builds grid** | Source aesthetic (keep) | Compact pass: search, subclass chips, denser stats/set/status; light+dark |
| **Build detail** | Heavier panels / action row density differs from tile chrome | Same square flap panels, display labels, mono IDs, DIM + Apply + Gap report |
| **Catalog** | Filter strip / detail chrome feels like a different board | Same raised tiles + hairline border + mono metadata as Builds cards |
| **Settings** | Card chrome / type hierarchy doesn’t match Builds tiles | Flap panels with ALL-CAPS labels; Sign in filled accent CTA (safety) |
| **Shell / rail** | Icon rail OK; mockup banners differ | Shared flap top bar + square rail selection wash |

**Key tasks:** (1) compact grid+filters · (2) detail+DIM+Gap · (3) optimizer · (4) catalog tiles · (5) Sign in visible.

**Tradeoffs.** Most consistent with shipped Builds look; less “new brand” than B.
Still gallery-not-table for 1,700 (virtualization if shipped).

**Rough build size if picked:** **L** (token layer + apply across tabs + dual theme).

**Screenshots**

- Light: [Builds](option-c/light/builds.png) · [Detail](option-c/light/build-detail.png) · [Catalog](option-c/light/catalog.png) · [Settings](option-c/light/settings.png)
- Dark: [Builds](option-c/dark/builds.png) · [Detail](option-c/dark/build-detail.png) · [Catalog](option-c/dark/catalog.png) · [Settings](option-c/dark/settings.png)

---

## Side-by-side

| | Option A | Option B | Option C |
| --- | --- | --- | --- |
| Primary metaphor | Dense list + detail | Subclass gallery (new look) | **Current Builds grid, extended** |
| Theme | Light Flap | Dark + element invent | Flap light + dark from same tokens |
| Matches today’s Builds cards | Partial | No | **Yes** |
| Consistency across tabs | Dual-pane only | Gallery only | Detail/Catalog/Settings match grid |
| If shipped | **M** | **L** | **L** |

## How screenshots were made

```bash
cd flutter/apps/windows_host
flutter test test/redesign_options/render_screenshots_test.dart --update-goldens
flutter test test/redesign_options/
```

Mockup widgets live under `flutter/apps/windows_host/test/redesign_options/`
(fixture-only; not imported by `lib/`).

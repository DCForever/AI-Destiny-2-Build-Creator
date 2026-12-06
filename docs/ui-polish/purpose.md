# UI polish — purpose brief

Desk UI polish pass for Destiny 2 Build Creator (Flutter). Recipe steps 0–7 only (no redesign options in this run). Branch: `dbd-37-ui-polish`.

## Who

**Daniel** — solo daily user. ~1,700 Warlock builds. Clarity and polish matter more than multi-user onboarding chrome.

## Where / device

| Target | Path | Role today |
| --- | --- | --- |
| **Windows desktop host (primary)** | `flutter/apps/windows_host` | Daily driver: Catalog · Sets · Builds · Settings |
| Mobile host | `flutter/apps/mobile_host` | Settings-only shell (UX rebuild baseline) |
| Web host (Jaspr) | `flutter/apps/web_host` | Separate web surface; not this polish scope |
| Widgetbook | `flutter/apps/widgetbook` | Design/iteration host, not product |

Primary polish surface: **Windows host** under Neutral stage / Matte Flap Ledger.

## Key tasks (from code)

1. **Browse / filter builds** — Builds tab (`BuildsMockPage`): search, exotic/subclass/set/readiness filters, grid/list, open a card.
2. **Open a build + its DIM link** — build detail: derived title, gear tables, DIM loadout presentation, Fill In / Optimize / Apply actions.
3. **Optimize armor (local)** — Armor pool + Optimize panels from DIM Armor CSV / Fill In cache (no live Bungie write until Apply).
4. **Browse catalog** — Catalog tab: weapons/armor modes, filters, owned vs manifest, detail pane.
5. **Bungie sign-in / inventory** — Settings: Public+PKCE OAuth, inventory sync, DIM CSV import, Warlock matrix path; Apply-to-character sign-in gate on Builds.

## Safety-critical controls

These must **never** be hidden, buried, or softened. Destructive / write actions stay visually distinct and keep confirmations.

| Control | Where | Notes |
| --- | --- | --- |
| **Sign in to Bungie** | Settings `OauthAccountCard`; Builds `ApplySignInDialog` | Public+PKCE; system browser; no embedded secret |
| **Apply to character** (transfer / equip) | Builds detail | Disabled with visible reason until signed-in + ready; progress/errors visible |
| **Inventory sync** | Settings | Explicit Sync; never silent |
| **Delete set** | Sets library | Confirm dialog; SET_IN_USE used-by honesty |
| **Optimize / Fill In confirm** | Builds / Sets / Bulk Fill In | Dry-run then Confirm; nothing written until Confirm |
| **Bulk Fill In** | Builds AppBar (Settings gate OFF by default) | Confirm before write |

**Out of scope for this polish (escalate, do not touch):** OAuth/token stores, write clients, route/auth wiring, save/delete paths, CI gating under `.github/`, live network, personal DIM inventory.

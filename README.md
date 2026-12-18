# Destiny 2 Build Creator

Local-first **Flutter / Dart** app for **assembling and maintaining Destiny 2 builds** on the final **9.7.0 / Edge of Fate** sandbox (Armor 3.0, set bonuses, artifacts, Anti-Champion 2.0).

Primary loop: **intent → compose → equip**.

You designate play-pattern intent (synergy types), compose a class-bound **Build** from reusable **Sets** and **Synergies** (with variants and soft guidance), then equip in-game or export to DIM when pins are owned-instance ready. Soft suggestions never auto-apply; illegal kits and exotic limits hard-block where the game does.

Product framing: [`PRODUCT.md`](./PRODUCT.md). **Docs map:** [`docs/README.md`](./docs/README.md). High-level **PRDs** live in Obsidian (`requirements/` junction → ProjectTracker `Projects/Destiny 2 Build Creator/`); recreate with `pwsh -File scripts/link-projecttracker-requirements.ps1`; git pointer [`docs/products/`](./docs/products/). Domain **law**: [`specs/domain-business-rules.md`](./specs/domain-business-rules.md), [`specs/domain-acceptance-criteria.md`](./specs/domain-acceptance-criteria.md), [`specs/business-rules.md`](./specs/business-rules.md). Historical Spec Kit: [`specs/_archive/`](./specs/_archive/). UX redesign: [`docs/ux-redesign/`](./docs/ux-redesign/).

## Stack

- **Flutter** Windows host (`flutter/apps/windows_host`) — primary desktop shell
- **Jaspr** web host (`flutter/apps/web_host`) — client SPA; Public + PKCE; Drift WASM/OPFS
- **Dart packages** under `flutter/packages/` — domain, DB, Bungie, storage, UI tokens
- **Bungie API** — manifest cache, OAuth (Public + PKCE by default), inventory sync, in-game equip
- **SQLite** (Drift) — builds, sets, synergies, inventory under platform StorageRoot
- **DIM** export when configured
- Melos / pub workspace; run Dart commands with **cwd = `flutter/`**

## Monorepo layout

- `flutter/` — Melos / pub workspace (packages + apps)
- `docs/`, `specs/` — shared product docs and Spec Kit
- Root `package.json` — Node only for CI safety scripts (`scripts/ci`, `scripts/synergy`)

## Getting started (Windows host)

```bash
cd flutter
dart pub get
cd apps/windows_host
flutter pub get
```

### Prerequisites

1. **Bungie API app** (Public + PKCE for the Windows host):
   - Create at <https://www.bungie.net/en/Application>
   - OAuth type **Public**
   - Redirect: `https://127.0.0.1:8765/callback`
   - Use that app’s Client Id and API key (never embed `BUNGIE_CLIENT_SECRET`)

2. **Launch** (from `flutter/apps/windows_host`):

```powershell
.\run-windows.ps1
# or fill .env.windows.local then the same script
```

See [`flutter/apps/windows_host/README.md`](./flutter/apps/windows_host/README.md) for OAuth, path-length junctions, and Flutter Driver.

### First-run in the app

1. **Settings** → confirm Redirect URI → **Sign in with Bungie**
2. Refresh / sync inventory so owned instances are available
3. Use **Catalog** and compose surfaces as they return via UX redesign (`docs/ux-redesign/`)

### Jaspr web host (optional)

```bash
cd flutter/apps/web_host
dart pub get
jaspr serve --dart-define=BUNGIE_CLIENT_ID=your_public_client_id
```

See [`flutter/apps/web_host/README.md`](./flutter/apps/web_host/README.md).

## Using the app

Primary surfaces (Windows host; areas return via redesign):

| Surface | Role |
| --- | --- |
| **Catalog** | Browse / owned inventory as a composition aid |
| **Settings** | OAuth, inventory sync, manifest status, theme |
| **Build / Sets / Synergy** | Compose spine — restored area-by-area via UX redesign |

Typical session:

1. Sign in + sync inventory when you need owned pins.
2. Optionally curate **Synergies** and **Sets**, or create them in-flow from Build.
3. On **Build**, set class-bound identity and designated synergy types, attach sets, pin instances, review soft coverage/stat guidance.
4. When the active variant is equip-ready, equip via Bungie or export to DIM.

Soft guidance and optimizer suggestions are **suggest-then-confirm** — nothing mutates silently.

Operator verification: **[DEBUG.md](./DEBUG.md)** and skill `verify-destiny-flutter`.

## Dart gates (from `flutter/`)

```bash
cd flutter
dart run tool/p0_parity_gate.dart
dart run tool/pure_package_graph_guard.dart
dart test
```

Focused host tests: see [`flutter/apps/windows_host/README.md`](./flutter/apps/windows_host/README.md).

## Project layout

- `flutter/packages/` — pure domain, Drift DB, Bungie, storage, UI tokens / Flutter widgets
- `flutter/apps/windows_host/` — primary Flutter desktop host
- `flutter/apps/web_host/` — Jaspr client SPA
- `flutter/apps/mobile_host/` — mobile shell
- `flutter/tool/` — gates and offline CLI helpers
- `specs/` — domain rules (`DBR-*` / `DAC-*` / `BR-*`) and `dart-*` slices
- `docs/ux-redesign/` — UI/UX redesign briefs and implementation shots
- `docs/`, `PRODUCT.md`, `DEBUG.md`, `DESIGN.md` — product and operator docs

## Related docs

| Doc | Contents |
| --- | --- |
| [`docs/README.md`](./docs/README.md) | **Start here** — documentation layers, CRs, what is live |
| [`PRODUCT.md`](./PRODUCT.md) | Purpose, positioning, capabilities, constraints |
| [`docs/products/README.md`](./docs/products/README.md) | Git pointer to Obsidian PRDs |
| [`docs/architecture/README.md`](./docs/architecture/README.md) | Port / ops index |
| [`docs/ux-redesign/README.md`](./docs/ux-redesign/README.md) | UI/UX redesign lanes |
| [`docs/ui-rules/README.md`](./docs/ui-rules/README.md) | Rule ID forms; point to domain specs / UX redesign |
| [`docs/atlas/README.md`](./docs/atlas/README.md) | Screenshot / journey notes (Flutter captures) |
| [`docs/synergy/README.md`](./docs/synergy/README.md) | Static synergy coverage table |
| [`DEBUG.md`](./DEBUG.md) | Operator verification (Flutter) |
| [`DESIGN.md`](./DESIGN.md) | Visual language |
| [`AGENTS.md`](./AGENTS.md) | Monorepo agent rules; points at stack guides |
| [`flutter/AGENTS.md`](./flutter/AGENTS.md) | Dart / Flutter / Jaspr agent rules |
| [`specs/README.md`](./specs/README.md) | Live domain law vs `_archive/` Spec Kit |
| [`flutter/packages/README.md`](./flutter/packages/README.md) | Package map |

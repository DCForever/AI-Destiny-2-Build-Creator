# Agent guide — Dart / Flutter / Jaspr (`flutter/`)

Parent: [`../AGENTS.md`](../AGENTS.md). Read parent first for domain + product-map.

## Workspace

- **Pub / Melos root:** this directory. Run Dart with **cwd = `flutter/`**.
- Hosts: `apps/windows_host`, `apps/mobile_host`, `apps/web_host`. Jaspr `web_host` is **not** a root workspace member — `dart pub get` inside that app.
- Launch helpers: skill `run-flutter-windows`, or `pwsh -File scripts/run-flutter-windows.ps1` from monorepo root.
- Package map: [`packages/README.md`](packages/README.md). Port decisions: [`../docs/multiplatform-dart-port-decisions.md`](../docs/multiplatform-dart-port-decisions.md).

Layout nest (Next vs Dart) is enforced by `node scripts/ci/check-monorepo-layout.mjs`.

## Purity & layering

- **`packages/domain`** and **`packages/sandbox_data`**: pure Dart — no Flutter/Jaspr/Drift/http/IO UI deps. **Enforced:** `dart run tool/pure_package_graph_guard.dart` / `dart run tool/p0_parity_gate.dart` (list: `tool/pure_packages.dart`).
- IO / Drift / Bungie HTTP live in dedicated packages; UI tokens in `ui_tokens` (no widgets); Flutter widgets in `ui_flutter` + hosts; Jaspr maps tokens to CSS in `web_host`.
- Soft guidance never auto-applies; hard blocks only per DBR/DAC.

## Auth / secrets (safety)

- Dart shells default to **Public + PKCE**. **Never** embed `BUNGIE_CLIENT_SECRET` / `SESSION_SECRET` via `fromEnvironment`, dart-define, or source literals.
- Windows host only: optional Confidential mode — user pastes credential into Settings; Credential Manager key `destiny2.bungie.oauth.client`. CI/release stay Public when unset.
- **Enforced:** `dart run tool/client_secret_scan.dart` (+ CI). Do not ship Next’s confidential secret into Flutter binaries.
- Paid Bungie write surface bans: `node scripts/ci/check-bungie-writes.mjs`.

## Gates

From **`flutter/`**: `p0_parity_gate`, `pure_package_graph_guard`, `dual_run_ops_gate`, `production_cutover_regate` under `tool/`. Dual-run Next paths are monorepo-relative (`web/NextJS/...`).

## Product map / Spec Kit

- Same surface IDs as Next; hub edits via monorepo `docs/product-map/` + `npm run product-map:sync`.
- Spec Kit `specs/dart-*`: **non-UI / system** only. UI/UX: [`docs/ux-redesign/`](../docs/ux-redesign/README.md). Policy **D-LANES** in port decisions.

## When touching Next.js

Stop and open [`../web/NextJS/AGENTS.md`](../web/NextJS/AGENTS.md). Shared product rules stay in monorepo `specs/` — do not duplicate rule text only in Dart.

## Specialized Grok Build Agents

Local roles under [`.grok/agents/`](.grok/agents/) when present: honor purity, Melos root, and package boundaries; never embed secrets; Public + PKCE only.

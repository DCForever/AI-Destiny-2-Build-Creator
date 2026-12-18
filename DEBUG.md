# Debug / operator verification (Flutter)

**Canonical operator guide** for local verification of the Destiny 2 Build Creator **Flutter** hosts. Production UI is the Windows Flutter host (`flutter/apps/windows_host`) and the Jaspr web host (`flutter/apps/web_host`).

> **Maintenance (required):** Update this file in the same change whenever you modify Flutter verification entrypoints, dry-run Apply flows, Driver capture, or related offline Bungie boundaries.

**Last reviewed:** 2026-12-18 (Node web app removed; Flutter-only)

---

## Access rules

| Rule | Behavior |
|------|----------|
| Product hosts | Flutter Windows + Jaspr web only. No Node web product tree. |
| Secrets | Public + PKCE by default. Never embed `BUNGIE_CLIENT_SECRET` / `SESSION_SECRET` via dart-define or source literals. |
| Live Bungie | Prefer offline dry-run boundaries for agent verification. |

---

## Primary verification path

Use the **verify-destiny-flutter** skill (`.cursor/skills/verify-destiny-flutter/`) for end-to-end evidence on Linux under Xvfb:

1. Launch `flutter/apps/windows_host` with Flutter Driver + offline dry-run Bungie boundary.
2. Drive Apply dry-run, Fill In, Builds library, Settings, and feature-toggle flows.
3. Capture screenshots/logs under the skill’s artifact paths.

Local launch helpers: skill `run-flutter-windows`, or `pwsh -File scripts/run-flutter-windows.ps1` from the monorepo root (cwd for Dart = `flutter/`).

---

## Package / gate checks (no UI)

From **`flutter/`**:

```bash
dart run tool/client_secret_scan.dart
dart run tool/pure_package_graph_guard.dart
dart run tool/dual_run_ops_gate.dart
dart run tool/p0_parity_gate.dart
```

Monorepo Node CI safety (from repo root):

```bash
node scripts/ci/check-monorepo-layout.mjs
node scripts/ci/check-debug-docs.mjs
node scripts/ci/check-bungie-writes.mjs
node scripts/ci/check-synergy-coverage.mjs
```

---

## Hosts

| Host | Path | Notes |
|------|------|-------|
| Windows Flutter | `flutter/apps/windows_host` | Primary desktop product |
| Jaspr web | `flutter/apps/web_host` | Dart web host (not a Node app) |
| Mobile Flutter | `flutter/apps/mobile_host` | Optional |
| Widgetbook | `flutter/apps/widgetbook` | Component gallery |

---

## Synergy coverage artifacts

Committed tables under `docs/synergy/` are refreshed with:

```bash
node --experimental-strip-types scripts/synergy/generate-coverage-table.mts
node --experimental-strip-types scripts/synergy/generate-coverage-table.mts --check
```

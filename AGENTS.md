# Agent guide — monorepo root

Multi-stack monorepo. Read the stack guide for the area you change.

| Area | Path | Agent guide |
| --- | --- | --- |
| Next.js web app | [`web/NextJS/`](web/NextJS/) | [`web/NextJS/AGENTS.md`](web/NextJS/AGENTS.md) |
| Dart / Flutter / Jaspr | [`flutter/`](flutter/) | [`flutter/AGENTS.md`](flutter/AGENTS.md) |
| Shared product / domain | [`specs/`](specs/), [`docs/`](docs/) | this file + [`docs/README.md`](docs/README.md) |

`CLAUDE.md` at repo root is `@AGENTS.md` (this file).

## Layout

Next lives under `web/NextJS/`; Dart/Melos under `flutter/`; shared docs/Spec Kit at monorepo root (`docs/`, `specs/`, `.specify/`). **Enforced:** `node scripts/ci/check-monorepo-layout.mjs` (CI). Do not undo the nest.

Root [`package.json`](package.json) is an npm **proxy** into `web/NextJS` (and docs-site). Dart commands: **cwd = `flutter/`**.

## High-level product requirements (Obsidian)

Working product descriptions live in the **ProjectTracker** vault (not duplicated under `docs/products/`).

| | |
| --- | --- |
| Soft link | [`requirements/`](requirements/) → ProjectTracker vault |
| Recreate | `pwsh -File scripts/link-projecttracker-requirements.ps1` |
| **Read first for intent/scope** | `requirements/Projects/Destiny 2 Build Creator/` |
| Git pointer | [`docs/products/README.md`](docs/products/README.md) |

**Doc layers:** [`docs/README.md`](docs/README.md). Law: three `specs/domain-*.md` / `business-rules.md`. Shipped Spec Kit history: [`specs/_archive/`](specs/_archive/) — do not extend. Curated site: `npm run docs:dev`.

## Domain & feature rules

When **planning** or **implementing** product behavior (any stack):

1. **Read first** (domain wins on conflict): vault intent (if mounted) → [`specs/domain-business-rules.md`](specs/domain-business-rules.md) (`DBR-*`) → [`specs/domain-acceptance-criteria.md`](specs/domain-acceptance-criteria.md) (`DAC-*`) → [`specs/business-rules.md`](specs/business-rules.md) (`BR-*`).
2. **Update those docs in the same change** when you ship or decide a product rule not already captured. Do not leave rules only in commits or chat.
3. Pure UI polish stays out of domain P1/P2 gates unless it encodes product semantics.
4. New system slices: `specs/dart-*`; product: `specs/046-*`+. Align with DBR/DAC. Index: [`specs/README.md`](specs/README.md).

## Product map / App Atlas

When changing user-visible UI (screens, tabs, modals, flows, gates): edit [`docs/product-map/`](docs/product-map/) hub YAML in the **same change**, then `npm run product-map:sync` and commit generated outputs. Rule **wording** stays in domain markdown; hub holds IDs/structure. Checklist: [`docs/product-map/CHECKLIST.md`](docs/product-map/CHECKLIST.md). Multi-platform: same surface id + `platforms.flutter-windows` ([`docs/product-map/FLUTTER.md`](docs/product-map/FLUTTER.md)) — do not fork DBR/DAC per platform. **Gate:** `npm run product-map:ci` (also on `npm run gate` / CI). Skip with `GATE_SKIP_PRODUCT_MAP=1` only when necessary.

## Spec Kit vs UI/UX

- Spec Kit (`.specify/`, live `specs/`): **non-UI / system** work. **D-LANES:** UI/UX uses [`docs/ux-redesign/`](docs/ux-redesign/README.md). Split features that need both. See [`docs/multiplatform-dart-port-decisions.md`](docs/multiplatform-dart-port-decisions.md).
- Default feature git base: `.specify/extensions/git/git-config.yml` (`base_branch`). Numbering: [`specs/_numbering.json`](specs/_numbering.json).

## Decisions

Structural layout decisions belong in ProjectTracker and, when durable for the port, [`docs/multiplatform-dart-port-decisions.md`](docs/multiplatform-dart-port-decisions.md).

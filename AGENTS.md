# Agent guide — monorepo root

Multi-stack monorepo. Read the stack guide for the area you change.

| Area | Path | Agent guide |
| --- | --- | --- |
| Next.js web app | [`web/NextJS/`](web/NextJS/) | [`web/NextJS/AGENTS.md`](web/NextJS/AGENTS.md) |
| Dart / Flutter / Jaspr | [`flutter/`](flutter/) | [`flutter/AGENTS.md`](flutter/AGENTS.md) |
| Shared product / domain | [`specs/`](specs/), [`docs/`](docs/) | this file + [`docs/README.md`](docs/README.md) |

`CLAUDE.md` at repo root is `@AGENTS.md` (this file).

## Shared agent rules (Layer 1)

Rules for any agent working in this repo (Copilot, Inkling, agy, Cursor, or a Grok Bot).

### Before coding
- State the goal and the smallest change that meets it in 1-2 sentences before editing.
- Keep each PR small and focused on one change.

### Safety
- Never read or print .env, anything under H:\Secrets, tokens, or API keys.
- Never copy, move, or delete files on D:, E:, Z:, or the NAS without Daniel's live OK.
- Never force-push. Never merge from a coding session (merges go through the PR merge gate after CI + Skeptic GREEN).
- If a change deletes or moves user data, migrates stored data, or touches auth or network listeners, stop and flag it for per-PR review by Daniel.

### Commit and PR contract
Every commit message and PR body states:
1. Why the change is made.
2. What changed.
3. The exact verification command and its result.
4. Any edits to tests, called out plainly.
5. The ticket: FEAT-YYYYMMDD-### or BUG-YYYYMMDD-###, or a line no-ticket: <reason>.

### Definition of done
- Local tests or a manual feature run verify the edit while coding.
- A PR is done and mergeable only when, on its exact head SHA:
  - CI is green (0 failed, 0 skipped).
  - For bot-driven PRs: Skeptic has given GREEN on that SHA, and the merge ask restates the goal, lists each pre-defined validation check with its result, and links directly to proof (CI run, test log, screenshot, or artifact) - "CI green" alone is not proof.
  - For Daniel-driven sessions: Skeptic review is optional and may be bypassed when Daniel is driving and reviewing the change directly; green CI on the head SHA and direct verification proof still apply.
- Any new commit voids earlier CI and Skeptic GREEN results.

### ProjectTracker (repo-local copy)
- Read the repo's local ProjectTracker copy at docs/projecttracker/ (Status.md and the FEAT/BUG ticket) before starting, when it exists. Do not rely on machine-specific vault paths.
- Refresh the local copy with scripts/sync-projecttracker.ps1: pass -Source <path to this project's ProjectTracker folder>, or set the PROJECTTRACKER_DIR environment variable to that folder. The destination defaults to docs/projecttracker. The script only copies; it never deletes or moves.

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

## Fresh worktree setup

- Node `>=20 <25` (CI uses 22). Run `npm ci` in `web/NextJS/`, and also in `docs-site/` if you edit the docs site.
- Flutter 3.44.9 (Dart SDK `^3.5.0`). Run `flutter pub get` in `flutter/`, and `dart pub get` in `flutter/apps/web_host/` (it is not a pub workspace member).
- Untracked files: only needed to run the app or sign in locally. Link the gitignored `.env` and certificate files from the main checkout with `pwsh -File scripts/link-worktree-env.ps1 -SourceRoot <main checkout> -Worktrees <this worktree>`. Unit tests and CI do not need them.
- Windows `MAX_PATH`: deep worktree paths make Flutter Windows MSBuild fail (for example MSB3491). Run `pwsh -File scripts/link-worktree-windows-build.ps1` and build from the short junction path; see `flutter/apps/windows_host/README.md`.
- Creating the env symlinks on Windows needs Developer Mode or an elevated shell; the short-path junctions do not.
- Verify web: `npm run gate` in `web/NextJS/`.
- Verify Dart/Flutter, from `flutter/`: `dart run tool/p0_parity_gate.dart`, `dart test`, and `flutter test`.

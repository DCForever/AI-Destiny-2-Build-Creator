# Bulk Fill In — approval plan (Daniel)

**Goal:** One pass runs the existing Fill In engine over every imported build so each is ready to Apply (owned gear only).  
**Smallest change:** Loop existing `matchFillIn` + `planFillInSubstitutes` + Apply-to-build persist behind a Settings toggle; dry-run → confirm → undo. No new optimizer.

## Files (implement later)
- `flutter/packages/domain` — thin bulk helper calling existing Fill In APIs (no rule changes).
- `flutter/packages/storage` — Settings toggle + bulk undo snapshot under `{StorageRoot}`.
- `flutter/apps/windows_host/lib/fill_in/` — extract “plan one build” from `fill_in_dialog.dart`; bulk dry-run/apply/cancel.
- `flutter/apps/windows_host/lib/builds_mock/` — AppBar **Fill In all builds** (gated) + dialog.
- `flutter/apps/windows_host/lib/settings/` — SwitchListTile (Appearance-tile pattern).
- Tests: domain loop, snapshot restore, host widgets, verify journey, no-Bungie guards.

## Loop
Load DIM caches once → for each build: map → `matchFillIn` → `planFillInSubstitutes` → stabilize (pins kept) → dry-run report only → on Confirm snapshot then apply via existing Apply-to-build path. Yield between builds; Cancel checked between builds.

## Dry-run report
`{ total, wouldFill, skipped, alreadyFilled, rows:[{ buildId, name, outcome, slotsFilled[], reason? }] }`  
Post-apply validation: filled/total + skip reasons; sample filled builds pass Apply dry-run with no empty slots; owned-only.

## Undo
Before writes: `snapshotMockBuild` all + copy `fill_in/missing_by_build.json` → `fill_in/bulk_undo_snapshot/`. One **Undo bulk Fill In** restores both.

## Toggle
`bulk_fill_in` — Settings **Bulk Fill In**; file `{StorageRoot}/settings/bulk_fill_in_enabled.txt` (`1`/`0`, atomic tmp+rename like matrix path). Off → hide AppBar action.

## Tests
Unit (counts, pins, skips, read-only); storage round-trip; widget (gate, Unfilled filter, Cancel, Undo); verify journey → report + Apply dry-run sample + `network_sent==0`.

## Size
**Medium** — Fill In core reused (Small algo) but host UX + ~1.7k scheduling + E2E validation. Not Large (no new matcher).

## Mockups
`mockups/bulk-fill-in-desktop.html` (`?scene=entry|dryrun|progress`).

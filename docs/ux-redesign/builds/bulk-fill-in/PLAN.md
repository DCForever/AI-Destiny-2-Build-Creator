# Bulk Fill In — approval plan (Daniel)

**Goal:** One pass runs the existing Fill In engine over the current Builds list scope so each in-scope build is ready to Apply (owned gear only).  
**Smallest change:** Loop existing `matchFillIn` + `planFillInSubstitutes` + Apply-to-build persist behind a Settings toggle; dry-run → confirm → undo. No new optimizer.

## Files (implement later)
- `flutter/packages/domain` — thin bulk helper calling existing Fill In APIs (no rule changes); accepts explicit build-id list.
- `flutter/packages/storage` — Settings toggle + bulk undo snapshot under `{StorageRoot}`.
- `flutter/apps/windows_host/lib/fill_in/` — extract “plan one build” from `fill_in_dialog.dart`; bulk dry-run/apply/cancel.
- `flutter/apps/windows_host/lib/builds_mock/` — AppBar action only (gated); label `Fill In all builds` / `Fill In N filtered builds`; dialog.
- `flutter/apps/windows_host/lib/settings/` — SwitchListTile; **default OFF** (settings-file pattern).
- Tests: domain loop + filtered-id scope, snapshot restore, host widgets, verify journey, no-Bungie guards.

## Loop / inputs
Scope = visible Builds list (search + filters). Freeze that id list at dry-run open; later filter changes do not alter Confirm. Load DIM caches once → for each in-scope id: map → `matchFillIn` → `planFillInSubstitutes` → stabilize (pins kept). **Complete-fill only:** any remaining empty slot → `skipped` + reason (no partial apply). Dry-run report only → on Confirm snapshot then apply via existing Apply-to-build path. Yield between builds; Cancel checked between builds (keeps already-written rows).

## Dry-run report
`{ scopeTotal, wouldFill, skipped, alreadyFilled, filtered: bool, rows:[{ buildId, name, outcome, slotsFilled[], reason? }] }`  
`scopeTotal` = frozen id count (not full library when filtered). Post-apply: filled/scopeTotal + skip reasons; sample filled builds pass Apply dry-run with no empty slots; owned-only.

## Undo
Before writes: `snapshotMockBuild` for in-scope builds + copy `fill_in/missing_by_build.json` → `fill_in/bulk_undo_snapshot/`. One **Undo bulk Fill In** restores both. Cancel mid-apply keeps partial writes until Undo.

## Toggle
`bulk_fill_in` — Settings **Bulk Fill In** (gate only; no Settings entry button); file `{StorageRoot}/settings/bulk_fill_in_enabled.txt` (`1`/`0`, atomic tmp+rename). **Default OFF** → hide AppBar action.

## Tests
Unit: complete-fill skip; pins; read-only; **only given build ids touched + negative assert unfiltered id unchanged**. Storage round-trip. Widget: gate, filtered label, Unfilled filter, Cancel, Undo. Verify journey → report + Apply dry-run sample + `network_sent==0`.

## Size
**Medium** — Fill In core reused; host UX + filtered scope freeze + ~1.7k scheduling + E2E. Not Large.

## Mockups
`mockups/bulk-fill-in-desktop.html` (`?scene=entry|dryrun|progress`). Locked 2026-12-04: AppBar-only entry; complete-fill skip; filtered subset; Cancel keeps / Undo reverts.

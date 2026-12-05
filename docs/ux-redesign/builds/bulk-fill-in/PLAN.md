# Bulk Fill In — implementation plan (Daniel approved 2026-12-04)

**Goal:** One pass runs the existing Fill In engine over the current Builds list scope so each in-scope build is ready to Apply (owned gear only).  
**Smallest change:** Loop existing `matchFillIn` + `planFillInSubstitutes` + Apply-to-build persist behind a Settings toggle; dry-run → confirm → undo. No new optimizer.

## Files
- `flutter/packages/domain` — `fill_in_bulk.dart` classify + assemble (no rule changes).
- `flutter/packages/storage` — `bulk_fill_in_enabled.txt` + `fill_in/bulk_undo_snapshot/`.
- `flutter/apps/windows_host/lib/fill_in/` — `fill_in_plan_one`, `fill_in_apply_build`, `bulk_fill_in_engine`.
- `flutter/apps/windows_host/lib/builds_mock/` — AppBar action (gated) + `bulk_fill_in_dialog.dart`.
- `flutter/apps/windows_host/lib/settings/` — SwitchListTile; **default OFF**.
- Tests: domain classify, storage round-trip, `skeptic_bulk_fill_in_*` host behavior.

## Loop / inputs
Scope = visible Builds list (search + filters). Freeze that id list at dry-run open. Load DIM caches once → for each in-scope id: map → `matchFillIn` → `planFillInSubstitutes` → stabilize (pins kept). **Complete-fill only:** any remaining empty slot → `skipped` + reason. Dry-run report only → on Confirm snapshot then apply via existing Apply-to-build path. Yield between builds; Cancel checked between builds (keeps already-written rows).

## Dry-run report
`{ scopeTotal, wouldFill, skipped, alreadyFilled, filtered, rows:[{ buildId, name, outcome, slotsFilled[], reason? }] }`

## Undo
Before writes: build snapshots + copy `fill_in/missing_by_build.json` → `fill_in/bulk_undo_snapshot/`. One **Undo bulk Fill In** restores both.

## Toggle
`bulk_fill_in_enabled.txt` (`1`/`0`, atomic tmp+rename). **Default OFF** → hide AppBar action.

## Safety
App store only. Never call Bungie; never move/equip/dismantle/delete inventory items.

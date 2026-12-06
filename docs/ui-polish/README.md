# UI polish (desk pass)

Recipe steps 0–7 for Destiny 2 Build Creator Flutter Windows host. Fixture data only; no Bungie/DIM writes; no personal inventory.

| Doc | Role |
| --- | --- |
| [purpose.md](purpose.md) | Who / where / key tasks / safety-critical controls |
| [screens.md](screens.md) | All-screens contract |
| [audit.md](audit.md) | Findings (fixed / deferred / restyle) |
| [before-after/](before-after/) | Golden before/after PNGs for fixed screens |

## Rerun commands (read-only / fixtures)

```bash
cd flutter/apps/windows_host

# Flows + pixel goldens (assert for real; same path as CI flutter · dart test)
flutter test test/ui_polish_flow_test.dart test/ui_polish_golden_baselines_test.dart

# Regenerate goldens on Linux, then compare (never loosen tolerance)
flutter test test/ui_polish_golden_baselines_test.dart --update-goldens
flutter test test/ui_polish_golden_baselines_test.dart

# Or via scripts (logs under gitignored .ui-polish-out/)
bash docs/ui-polish/scripts/run-ui-polish-tests.sh
bash docs/ui-polish/scripts/update-goldens.sh
```

## Golden determinism

Pixel goldens run in CI. Harness uses fixed 1280×800 / 720×800 at DPR 1.0, Ahem text (custom font assets omitted), NoSplash, `debugDisableShadows`, and flutter_test’s non-live HTTP for `Image.network`. Do not edit `.github/` for this pass.

# UI Atlas

Runtime **screenshots**, journey browse notes, and capture plans for Destiny 2 Build Creator (Flutter hosts).

**Structure and journeys** are driven by domain specs + [`docs/ux-redesign/`](../ux-redesign/README.md). The former product-map hub / companion viewer is retired.

## Browse

Historical Atlas artifacts may still live under this folder (`manifest.json`, `ui-rules-links.json`, `screenshots/`). Prefer UX redesign implementation shots for new work:

- Briefs: [`docs/ux-redesign/`](../ux-redesign/README.md)
- Flutter Driver / agent captures: skill `verify-destiny-flutter` / `flutter-windows-debug-driver`

## What is generated vs captured

| Artifact | Source |
|----------|--------|
| `manifest.json` / `ui-rules-links.json` | **Historical** — do not treat as SSoT |
| `screenshots/*.png` | Captured images (often gitignored) |
| `screenshots/flutter-windows/` | Flutter capture plan / PNGs |

## Capture (Flutter Windows)

Use the Windows host with Flutter Driver (see [`flutter/apps/windows_host/README.md`](../../flutter/apps/windows_host/README.md)):

```powershell
cd flutter/apps/windows_host
.\run-windows.ps1 -EnableFlutterDriver
```

Or MCP `launch_app` with `target=lib/main_mcp.dart`, then Driver screenshots into `docs/ux-redesign/<area>/implementation-shots/`.

## Related

| Doc | Contents |
|-----|----------|
| [ux-redesign README](../ux-redesign/README.md) | UI/UX redesign lanes |
| [ui-rules README](../ui-rules/README.md) | Rule ID forms → domain specs |
| [DEBUG.md](../../DEBUG.md) | Operator verification |

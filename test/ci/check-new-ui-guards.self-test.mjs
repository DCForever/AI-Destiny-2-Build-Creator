#!/usr/bin/env node
/** Seeded-failure fixtures for scripts/ci/check-new-ui-guards*.mjs */
import { runNewUiGuards } from "../../scripts/ci/check-new-ui-guards.mjs";
import {
  findBoundaryViolations,
  findCredentialBanViolations,
  findGoldenLockViolations,
  hasLabel,
  isAllowedOutsideNewUi,
  parseNameStatus,
  shouldEnforceNewUiGuards,
} from "../../scripts/ci/check-new-ui-guards-lib.mjs";

function ok(name, fn) {
  fn();
  console.log(`PASS ${name}`);
}

ok("allowlist accepts app.dart + builds_mock_page*.dart", () => {
  if (!isAllowedOutsideNewUi("flutter/apps/windows_host/lib/app.dart")) {
    throw new Error("app.dart must be allowlisted");
  }
  if (
    !isAllowedOutsideNewUi(
      "flutter/apps/windows_host/lib/builds_mock/builds_mock_page_rail.dart",
    )
  ) {
    throw new Error("builds_mock_page*.dart must match");
  }
});

ok("boundary fails for file outside allowlist", () => {
  const v = findBoundaryViolations([
    "flutter/apps/windows_host/lib/new_ui/shell/new_ui_shell.dart",
    "flutter/apps/windows_host/lib/sets/sets_library_page.dart",
  ]);
  if (!v.includes("flutter/apps/windows_host/lib/sets/sets_library_page.dart")) {
    throw new Error(`expected sets violation, got ${JSON.stringify(v)}`);
  }
  if (v.some((p) => p.includes("/new_ui/"))) {
    throw new Error("new_ui paths must not be boundary violations");
  }
});

ok("golden lock fails when existing PNG modified without label", () => {
  const entries = parseNameStatus(
    "M\tflutter/apps/windows_host/test/goldens/ui_polish/shell_builds_desktop.png\n",
  );
  const v = findGoldenLockViolations(entries, ["new-ui"]);
  if (!v.length) throw new Error("expected golden lock violation");
});

ok("golden lock allows modification with golden-change label", () => {
  const entries = parseNameStatus(
    "M\tflutter/apps/windows_host/test/goldens/ui_polish/shell_settings_desktop.png\n",
  );
  const v = findGoldenLockViolations(entries, ["new-ui", "golden-change"]);
  if (v.length) throw new Error(`unexpected ${JSON.stringify(v)}`);
});

ok("golden lock allows new new-UI goldens without golden-change", () => {
  const entries = parseNameStatus(
    "A\tflutter/apps/windows_host/test/goldens/new_ui/shell_rail_desktop.png\n",
  );
  const v = findGoldenLockViolations(entries, ["new-ui"]);
  if (v.length) {
    throw new Error(`new new-ui golden blocked: ${JSON.stringify(v)}`);
  }
});

ok("credential ban fails for oauth_account_card.dart", () => {
  const v = findCredentialBanViolations([
    "flutter/apps/windows_host/lib/settings/oauth_account_card.dart",
  ]);
  if (!v.length) throw new Error("expected oauth ban");
});

ok("credential ban fails for packages/bungie path", () => {
  const v = findCredentialBanViolations([
    "flutter/packages/bungie/lib/src/oauth/token_store.dart",
  ]);
  if (!v.length) throw new Error("expected bungie ban");
});

ok("enforce when new-ui label present", () => {
  if (!shouldEnforceNewUiGuards(["new-ui"], [])) {
    throw new Error("label must enforce");
  }
  if (!hasLabel(["new-ui"], "new-ui")) throw new Error("hasLabel");
});

ok("enforce when lib/new_ui path touched without label", () => {
  if (
    !shouldEnforceNewUiGuards(
      [],
      ["flutter/apps/windows_host/lib/new_ui/theme/new_ui_tokens.dart"],
    )
  ) {
    throw new Error("new_ui path must enforce");
  }
});

ok("runNewUiGuards fails closed on seeded outside-allowlist file", () => {
  const result = runNewUiGuards({
    labels: ["new-ui"],
    enforce: true,
    paths: [
      "flutter/apps/windows_host/lib/new_ui/shell/new_ui_shell.dart",
      "flutter/apps/windows_host/lib/widgets/some_helper.dart",
    ],
    entries: [
      {
        status: "A",
        path: "flutter/apps/windows_host/lib/new_ui/shell/new_ui_shell.dart",
      },
      {
        status: "M",
        path: "flutter/apps/windows_host/lib/widgets/some_helper.dart",
      },
    ],
  });
  if (result.ok) throw new Error("seeded boundary must fail");
  if (!result.report.boundary.length) throw new Error("missing boundary");
});

ok("runNewUiGuards fails closed on touched golden without label", () => {
  const result = runNewUiGuards({
    labels: ["new-ui"],
    enforce: true,
    paths: [
      "flutter/apps/windows_host/test/goldens/ui_polish/shell_catalog_desktop.png",
    ],
    entries: [
      {
        status: "M",
        path: "flutter/apps/windows_host/test/goldens/ui_polish/shell_catalog_desktop.png",
      },
    ],
  });
  if (result.ok) throw new Error("seeded golden must fail");
  if (!result.report.goldenLock.length) throw new Error("missing golden");
});

ok("runNewUiGuards fails closed on touched oauth file", () => {
  const result = runNewUiGuards({
    labels: ["new-ui"],
    enforce: true,
    paths: [
      "flutter/apps/windows_host/lib/settings/oauth_account_card.dart",
    ],
    entries: [
      {
        status: "M",
        path: "flutter/apps/windows_host/lib/settings/oauth_account_card.dart",
      },
    ],
  });
  if (result.ok) throw new Error("seeded oauth must fail");
  if (!result.report.credentialBan.length) {
    throw new Error("missing credential ban");
  }
});

console.log("All new-ui guard self-tests passed.");

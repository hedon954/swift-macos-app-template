---
name: swift-app-verify
description: Verify Swift app changes, run static checks and XCTest, diagnose build failures, and report the evidence.
---

Use `make check` during development. Reproduce individual test failures with `TEST_FILTER`. Inspect the generated result bundle with `xcrun xcresulttool` when needed. Clear the test filter for the final `make verify` run.

Check the observable outcomes in the requirement. Exercise windows, menu commands, and keyboard shortcuts in the app built from this checkout. Distinguish automated results, observed interactions, and environments still to be tested. When changing install paths or naming, test an initial install and a second upgrade in a temporary `INSTALL_DIR`.

Use the [active indexes](../../../docs/README.md) to check the affected PRD acceptance criteria, runtime checks in the TDD, and accepted ADRs. Run `make docs-check` to verify document links.

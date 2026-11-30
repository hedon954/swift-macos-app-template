---
name: swift-app-implement
description: Implement requirements, fix regressions, or change project configuration in a SwiftUI app derived from this template.
---

Start from the affected PRD acceptance criterion or reproduction steps. Locate the implementation and its closest tests. Verify the change through the normal app entry point, including behavior after restart when data is persisted.

Edit `project.yml` for project structure and `Config/App.xcconfig` for the product name, bundle ID, and version. Run `make generate` to refresh the Xcode project. Use `make run` to open this checkout's Debug build and `make upgrade` when asked to update the local installation. Run a regression test with `make test TEST_FILTER=SwiftAppTests/TestClass/testMethod`.

When a change affects behavior or design boundaries, update the TDD's state transitions, failure paths, and verification steps. Add user-visible changes to the Unreleased section of the changelog.

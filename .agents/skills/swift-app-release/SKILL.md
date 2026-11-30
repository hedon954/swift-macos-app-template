---
name: swift-app-release
description: Prepare a macOS release, verify a Universal 2 DMG, or publish an authorized release with a GitHub tag.
---

Review what shipped since the last release tag. Move the corresponding user-visible changes from Unreleased into this version's changelog entry. Cover compatibility, privacy, migration, and known limitations where applicable. Set the marketing version and increment the build number in `Config/App.xcconfig`. Follow the [document lifecycle](../../../docs/README.md) to update indexes and review documents leaving the three-version window.

Preview the English release notes with `make release-notes RELEASE_TAG=vX.Y.Z`. Run `make release RELEASE_TAG=vX.Y.Z` for the same version, then inspect the resulting DMG, signing identity, and Mach-O architectures. Report arm64 XCTest results and any testing on Intel hardware separately. Use `make upgrade` for local trials.

When asked to publish, create an annotated tag at the verified commit. Include the version, a summary, and a reference to the changelog, then push the tag. The release workflow verifies the build again and uploads the DMG. Check the GitHub Release version, assets, and body. The app reads the same Markdown for its update window. The default build uses ad hoc signing. Configure Developer ID signing and notarization for public distribution through Gatekeeper.

---
name: swift-app-release
description: Prepare a macOS release, verify a Universal 2 DMG, or publish an authorized release with a GitHub tag.
---

Review user-visible changes since the previous tag. Set the version and build number in `Config/App.xcconfig`, then run `make release RELEASE_TAG=vX.Y.Z`. Inspect the DMG, signing identity, and Mach-O architectures. Report arm64 XCTest results and any testing on Intel hardware separately.

Use `make upgrade` for local trials. When asked to publish, push the matching tag from the verified commit. The release workflow runs verification again and uploads the DMG. Check the actual GitHub Release version and assets. The default build uses ad hoc signing. Configure Developer ID signing and notarization for public distribution through Gatekeeper.

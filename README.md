# Swift macOS App Template

Create a repository using GitHub's **Use this template** button. On an Apple Silicon Mac with full Xcode (Swift 6), Homebrew, and Python 3, run the following commands.

```sh
make setup
make verify
make upgrade
```

Set the app name, bundle ID, version, and build number in `Config/App.xcconfig`. The internal scheme is `SwiftApp`. Set the minimum OS version in `project.yml`.

Set `UPDATE_REPOSITORY` in `Config/App.xcconfig` to your product's public GitHub repository in `owner/repo` format. Leave it empty to show only the version and build number in Settings. When configured, the app menu and the Updates pane can check for a release and open its download page. Release builds check on launch at most once per 24 hours by default. Debug builds disable launch checks by default.

- `make upgrade` builds an arm64 Release app, quits the previous app at the destination, and installs the new build. Reopen it from the Dock. The default destination is `/Applications`. Override it with `make upgrade INSTALL_DIR="$HOME/Applications"`.
- `make run` opens the arm64 Debug build for this checkout. Run a specific test with `make test TEST_FILTER=SwiftAppTests/AppBundleTests`.
- `make release` verifies the project, creates `build/release/<app>-<version>.dmg`, and checks every Mach-O binary for both arm64 and x86_64. Pushing a matching `v*` version tag triggers the GitHub Release workflow. The template uses ad hoc signing by default. Apple notarization requires separate configuration.
- Run `make` to list all commands. The repository includes the automation scripts and engineering skills.

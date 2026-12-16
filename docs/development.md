# Development

CmdBar is built with Swift, SwiftUI, and AppKit with **zero third-party
dependencies** and targets **macOS 26.0+**.

## Building

```bash
# Debug build
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -configuration Debug build

# Release archive
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -configuration Release archive -archivePath build/CmdBar.xcarchive
```

## Testing

```bash
# Run all tests
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' test

# Unit tests only (Swift Testing)
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -only-testing:CmdBarTests test

# UI tests only (XCTest)
xcodebuild -project CmdBar.xcodeproj -scheme CmdBar -destination 'platform=macOS' -only-testing:CmdBarUITests test
```

## SourceKit-LSP / `buildServer.json`

To enable SourceKit-LSP in editors outside Xcode (such as Neovim or VS Code),
generate a `buildServer.json` file at the repository root using
[`xcode-build-server`](https://github.com/SolaWing/xcode-build-server)
(`brew install xcode-build-server`):

```bash
rm -rf .bundle
xcodebuild build -project CmdBar.xcodeproj -scheme CmdBar -configuration Debug -resultBundlePath .bundle
xcode-build-server config -project CmdBar.xcodeproj -scheme CmdBar
```

## Project Notes

- **Folder-synchronized Xcode project**: Adding or removing `.swift` files under
  `CmdBar/`, `CmdBarTests/`, or `CmdBarUITests/` automatically updates target
  membership.
- **Signing & Entitlements**: Non-sandboxed (`ENABLE_APP_SANDBOX = NO`) with
  Hardened Runtime (`ENABLE_HARDENED_RUNTIME = YES`). Entitlements live in
  `CmdBar/CmdBar.entitlements`.
- If you switch between Xcode debug builds and signed release builds, see
  [Permissions Troubleshooting](permissions.md#troubleshooting-permissions-not-recognized-after-switching-builds).

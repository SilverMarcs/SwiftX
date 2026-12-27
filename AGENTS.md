## Project facts

- One Xcode project, `Birdie.xcodeproj`, one app scheme, `Birdie`. Bundle ID `com.SilverMarcs.SwiftX`, App Store Connect app ID `6823882190`.
- Platforms: iOS, iPadOS and macOS 26. No test targets, so verify with builds:
  - `xcslot xcodebuild -project Birdie.xcodeproj -scheme Birdie -destination 'generic/platform=iOS Simulator' build`
  - `xcslot xcodebuild -project Birdie.xcodeproj -scheme Birdie -destination 'platform=macOS' build`
- One package dependency, `SwiftMediaViewer` (tracks `main`). Its local checkout is `~/Developer/Xcode/Frameworks/SwiftMediaViewer`.
- Keep `COMPILATION_CACHE_ENABLE_CACHING` off: it grew to about 15 GB per build folder.

## Releases

- A push to `main` runs `.github/workflows/app-store-release.yml`: it picks the version, starts Xcode Cloud (manual start) and submits to App Review. Changes that only touch `*.md`, `Screenshots/` or `.github/` don't release.
- CI picks the version: it keeps `MARKETING_VERSION` until the App Store has used it, otherwise it adds 1 to the last number of the newest App Store version and commits the bump. Don't bump versions locally.
- A push pulls back a version already waiting for App Review and resubmits it with the new build. Put `[skip ci]` in the commit message to push without releasing.

## Git

- Run git as its own plain command from your worktree, not chained with builds or `cd`.

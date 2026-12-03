# Build

## Requirements

- Xcode 16 or later with the Metal Toolchain.
- The app runs on iOS 17, iPadOS 17 and macOS 14 or later.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) generates `SquareWar.xcodeproj` from `project.yml`.

## Steps

```bash
brew install xcodegen
xcodegen generate
open SquareWar.xcodeproj
```

Pick the **SquareWar** scheme and a Mac, iPhone or iPad destination.

From the command line, without signing:

```bash
xcodebuild -project SquareWar.xcodeproj -scheme SquareWar -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project SquareWar.xcodeproj -scheme SquareWar -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## Signing and capabilities

Signing is automatic with the team set in `project.yml`. The entitlements in `Config/` ask for:

- **Game Center** (achievements and leaderboards, see [GameCenter.md](GameCenter.md));
- **iCloud key-value storage** (progress and statistics on every device);
- on the Mac, the app sandbox with network client and server (local network play), Bluetooth and USB (controllers).

When the app ID is first registered, Xcode adds the Game Center and iCloud capabilities to it. No certificates or keys are kept in the repository.

## Version

`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`. The bundle identifier is `dev.ividi.squarewar`.

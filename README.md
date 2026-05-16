# BLE Hello Starters

This workspace contains two starter apps for your BLE verification setup.

- `MacPeripheralHello`: macOS SwiftUI app for the future BLE peripheral role.
- `iPhoneCentralHello`: iOS SwiftUI app (iPhone) for the future BLE central role.

## Prerequisites

You need full Xcode installed and selected for builds that use `xcodebuild`.

If Xcode is installed but Command Line Tools is currently selected, use one of these approaches:

```sh
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
```

or keep the global setting unchanged and prefix build commands with:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

If this machine has never used full Xcode from the command line, accept the license first:

```sh
sudo xcodebuild -license
```

## Generate Projects

```sh
cd MacPeripheralHello && xcodegen generate
cd ../iPhoneCentralHello && xcodegen generate
```

## Open in Xcode

```sh
open MacPeripheralHello/MacPeripheralHello.xcodeproj
open iPhoneCentralHello/iPhoneCentralHello.xcodeproj
```

If you run commands from outside the repository root, move to the Git top-level first:

```sh
cd "$(git rev-parse --show-toplevel)"
open MacPeripheralHello/MacPeripheralHello.xcodeproj
open iPhoneCentralHello/iPhoneCentralHello.xcodeproj
```

## Build from Terminal

macOS app:

```sh
cd MacPeripheralHello
xcodegen generate
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project MacPeripheralHello.xcodeproj -scheme MacPeripheralHello -sdk macosx build
```

iPhone app for simulator:

```sh
cd iPhoneCentralHello
xcodegen generate
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project iPhoneCentralHello.xcodeproj -scheme iPhoneCentralHello -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' build
```
# BLE Slide Remote Starters

This workspace contains two starter apps for your BLE verification setup.

- `SlidePeripheral`: macOS SwiftUI app for the future BLE peripheral role.
- `SlideRemote`: iOS SwiftUI app (iPhone) for the future BLE central role.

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
cd SlidePeripheral && xcodegen generate
cd ../SlideRemote && xcodegen generate
```

## Open in Xcode

```sh
open SlidePeripheral/SlidePeripheral.xcodeproj
open SlideRemote/SlideRemote.xcodeproj
```

If you run commands from outside the repository root, move to the Git top-level first:

```sh
cd "$(git rev-parse --show-toplevel)"
open SlidePeripheral/SlidePeripheral.xcodeproj
open SlideRemote/SlideRemote.xcodeproj
```

## Build from Terminal

macOS app:

```sh
cd SlidePeripheral
xcodegen generate
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project SlidePeripheral.xcodeproj -scheme SlidePeripheral -sdk macosx build
```

iPhone app for simulator:

```sh
cd SlideRemote
xcodegen generate
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project SlideRemote.xcodeproj -scheme SlideRemote -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' build
```

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).
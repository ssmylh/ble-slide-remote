# BLE 動作検証 進捗メモ

最終更新: 2026-05-16

---

## 構成

| 役割 | デバイス | アプリ |
|------|---------|--------|
| BLE Peripheral（発信側） | Mac（開発機） | MacPeripheralHello |
| BLE Central（受信側） | iPhone SE (iOS 26.2.1) | iPhoneCentralHello |

---

## 完了済み

- [x] Xcode 26.5 インストール・初期設定（iOS SDK ダウンロード済み）
- [x] `xcode-select` を Xcode 本体に切り替え済み
- [x] XcodeGen インストール済み（`/opt/homebrew/bin/xcodegen`）
- [x] `MacPeripheralHello` 作成・Mac 実機で Hello, World 表示確認済み
- [x] `iPhoneCentralHello` 作成・iPhone 実機で Hello, World 表示確認済み
- [x] iPhone の Developer Mode ON 済み
- [x] iPhone の開発者証明書信頼設定済み（設定 → 一般 → VPN とデバイス管理）

---

## 次にやること：BLE 最小接続テスト

実装は完了。残りは実機での接続確認。

### ステップ 1：Mac 側に Peripheral コードを追加

`MacPeripheralHello` に CoreBluetooth の Peripheral 実装を追加する。
- [x] Service UUID: `12345678-1234-5678-1234-56789ABCDEF0`
- [x] Characteristic UUID: `12345678-1234-5678-1234-56789ABCDEF1`
- [x] サービス公開
- [x] アドバタイズ開始
- [x] 読み取り要求に応答
- [x] Subscribe 時に通知送信

### ステップ 2：iPhone 側に Central コードを追加

`iPhoneCentralHello` に CoreBluetooth の Central 実装を追加する。
- [x] UUID 指定スキャン
- [x] デバイス検出をログ/画面に表示
- [x] 接続
- [x] Service/Characteristic 探索
- [x] read + notify 受信表示

### ステップ 3：接続確認

- [x] iPhone 側で Mac を検出できることを確認
- [x] 接続して文字列を read できることを確認
- [x] subscribe 後に notify を受信できることを確認

### 実機テスト時の確認ポイント

- Mac アプリに `Advertising started` が出る
- iPhone アプリに `Discovered:` と `Connected` が出る
- iPhone アプリに `Received message: Hello from MacPeripheralHello` が出る

---

## プロジェクトの場所（リポジトリルート基準）

```
./
├── MacPeripheralHello/
│   ├── project.yml
│   ├── MacPeripheralHello.xcodeproj  ← Xcode で開く
│   └── Sources/MacPeripheralHello/
│       ├── MacPeripheralHelloApp.swift
│       └── ContentView.swift
├── iPhoneCentralHello/
│   ├── project.yml
│   ├── iPhoneCentralHello.xcodeproj  ← Xcode で開く
│   └── Sources/iPhoneCentralHello/
│       ├── iPhoneCentralHelloApp.swift
│       └── ContentView.swift
└── README.md
```

---

## 明日の再開手順

### Mac 側を開く

```sh
open MacPeripheralHello/MacPeripheralHello.xcodeproj
```

Xcode で Scheme: `MacPeripheralHello`、実行先: `My Mac` を選んで Run。

### iPhone 側を開く

```sh
open iPhoneCentralHello/iPhoneCentralHello.xcodeproj
```

iPhone を USB 接続 → ロック解除 → Xcode で実行先を iPhone に変更して Run。

### project.yml を変更した場合は再生成が必要

```sh
cd MacPeripheralHello && xcodegen generate
cd ../iPhoneCentralHello && xcodegen generate
```

任意の場所から実行する場合（Git 管理向け）:

```sh
cd "$(git rev-parse --show-toplevel)"
open MacPeripheralHello/MacPeripheralHello.xcodeproj
open iPhoneCentralHello/iPhoneCentralHello.xcodeproj
cd MacPeripheralHello && xcodegen generate
cd ../iPhoneCentralHello && xcodegen generate
```

補足（Scheme 再発防止）:
- `MacPeripheralHello/project.yml` に `schemes` を明示し `shared: true` を設定済み
- 再生成後に `MacPeripheralHello.xcodeproj/xcshareddata/xcschemes/MacPeripheralHello.xcscheme` が存在することを確認

---

## 環境メモ

- Xcode: 26.5 (17F42)
- macOS: 26.4.1
- iOS SDK: 26.5（ダウンロード済み）
- iPhone SE: iOS 26.2.1 (23C71)
- `xcode-select -p` → `/Applications/Xcode.app/Contents/Developer`
- XcodeGen: 2.45.4

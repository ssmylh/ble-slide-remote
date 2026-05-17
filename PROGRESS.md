# BLE 動作検証 進捗メモ

最終更新: 2026-05-17（ペアリング/ボンディングの整理追記、Phase 4 残項目の確認手順を追加）

---

## 名称変更メモ（2026-05-17）

- MacPeripheralHello → SlidePeripheral
- iPhoneCentralHello → SlideRemote

補足:
- 2026-05-17 以前の実施ログは当時の旧名称のまま記載
- 現在の手順・パス表記は新名称に更新

---

## 構成

| 役割 | デバイス | アプリ |
|------|---------|--------|
| BLE Peripheral（発信側） | Mac（開発機） | SlidePeripheral |
| BLE Central（受信側） | iPhone SE (iOS 26.2.1) | SlideRemote |

---

## 完了済み

- [x] Xcode 26.5 インストール・初期設定（iOS SDK ダウンロード済み）
- [x] `xcode-select` を Xcode 本体に切り替え済み
- [x] XcodeGen インストール済み（`/opt/homebrew/bin/xcodegen`）
- [x] `SlidePeripheral` 作成・Mac 実機で Hello, World 表示確認済み
- [x] `SlideRemote` 作成・iPhone 実機で Hello, World 表示確認済み
- [x] iPhone の Developer Mode ON 済み
- [x] iPhone の開発者証明書信頼設定済み（設定 → 一般 → VPN とデバイス管理）
- [x] MIT ライセンス（`LICENSE`）を追加済み

---

## 次にやること：BLE 最小接続テスト

実装は完了。残りは実機での接続確認。

### ステップ 1：Mac 側に Peripheral コードを追加

`SlidePeripheral` に CoreBluetooth の Peripheral 実装を追加する。
- [x] Service UUID: `12345678-1234-5678-1234-56789ABCDEF0`
- [x] Characteristic UUID: `12345678-1234-5678-1234-56789ABCDEF1`
- [x] サービス公開
- [x] アドバタイズ開始
- [x] 読み取り要求に応答
- [x] Subscribe 時に通知送信

### ステップ 2：iPhone 側に Central コードを追加

`SlideRemote` に CoreBluetooth の Central 実装を追加する。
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
- iPhone アプリに `Received message: Hello from SlidePeripheral` が出る

---

## 次にやること：LE Secure Connections 対応（セキュリティ優先）

方針: ペイロード平文のままでも、リンク層で暗号化 + 認証された状態で read/notify させる。

### フェーズ 0：要件の確定（仕様確認）

- [x] CoreBluetooth で「暗号化必須」にできる項目を確認
- [x] CoreBluetooth で「認証（MITM）必須」にできる項目を確認
- [x] macOS + iOS の組み合わせで出るペアリング UI（Numeric Comparison / Passkey Entry）の実機挙動を確認
  - ダイアログは Mac 側に表示された（Numeric Comparison）
  - 拒否すると iPhone 側に Value update error / Notification state error が出ることを確認

実施手順（この順で実行）:

1. CoreBluetooth の API で使う protection level を確定する（read/write/notify/indicate）
2. 未ペアリング状態を作る（Mac/iPhone 両方のペアリング情報を削除）
3. iPhone から接続し、初回にペアリング UI が出るかを確認する
4. ペアリング拒否時の挙動を確認する（接続失敗または read/notify 不可）
5. ペアリング承認時の挙動を確認する（read/notify 成功）
6. 2 回目接続で再ペアリング不要かを確認する

判定メモ（フェーズ 0 の終了条件）:

- 「暗号化必須」は Characteristic permissions/properties で強制できる
- Association Model（Numeric Comparison 固定など）はアプリから固定できず、OS とデバイス能力に依存する
- 本プロジェクトでは「暗号化必須 + 実機で出る UI を受け入れる」を採用する

**ペアリング（ボンディング）の範囲:**

- **ペアリングの有効範囲**: デバイス間（デバイス間に一度確立された暗号化鍵は再接続時に再利用される）
- **暗号化必須の適用範囲**: 各 Characteristic の permissions/properties（一度ペアリング済みなら、その鍵を使って暗号化が必須の属性全てにアクセス可能）
- つまり、Service UUID や Characteristic UUID に紐付くのではなく、BLE リンク層に紐付く

**通常の Bluetooth ペアリングとの関係（整理）:**

- 見た目（設定画面）ではどちらも「登録済み/接続済み」として表示されるため、同じに見えることが多い
- ただし技術的には、通常 Bluetooth（BR/EDR）と BLE はリンク方式が異なる
- 本プロジェクトは BLE のボンディング鍵を再利用し、GATT の read/write/notify のアクセス制御（暗号化必須）まで使っている点が実装上の要点

実施ログ:

| 日時 | 端末状態 | 操作 | 結果 | 判定 |
|------|----------|------|------|------|
| 2026-05-16 | 未ペアリング | iPhone から接続 → Mac でペアリング拒否 | iPhone に Value update error / Notification state error | OK |
| 2026-05-16 | 未ペアリング | iPhone から接続 → Mac でペアリング承認 | iPhone に Received message 表示、双方で「接続済み」 | OK |
| 2026-05-16 | 既ペアリング | アプリ再起動後に再接続 | UI なしで Received message 表示 | OK |
| 2026-05-16 | 既ペアリング | iPhone と Mac 再起動後に再接続 | UI なしで Received message 表示 | OK |
| 2026-05-16 | 未ペアリング | iPhone から接続 → Mac でペアリング拒否（異常系） | iPhone に Value update error / Notification state error、接続失敗ログを確認 | OK |
| 2026-05-16 | ペアリング情報削除後 | Mac/iPhone のペアリング情報を削除して再接続 | 初回と同じ手順で再ペアリングし、Received message 表示 | OK |

作業メモ（2026-05-16）:

- フェーズ 1 のコード変更として、Mac Peripheral の Characteristic を encrypted read/notify 必須に変更する
- 変更後は実機で「拒否時失敗 / 承認時成功」を確認してチェックを更新する

### フェーズ 1：Mac Peripheral 側の保護設定

- [x] Characteristic permissions を暗号化必須へ変更
- [x] notify/read のいずれも非暗号化リンクで失敗することをログで可視化
  - ペアリング拒否時に iPhone 側で Value update error / Notification state error を確認
- [x] 既存の read + notify シナリオが暗号化後に動作することを確認
設計メモ（なぜ Mac 側の変更が先か）:

- アクセス制御の主体は Peripheral 側（Mac）で、Characteristic の properties/permissions で暗号化必須を強制できる
- Central 側（iPhone）は Peripheral の制約に従って接続するため、最小要件としては Mac 側変更のみで成立する
- ただし運用上は iPhone 側にも改善余地がある（失敗理由の詳細ログ、再試行導線、状態表示の明確化）

### フェーズ 2：iPhone Central 側の接続フロー確認

- [x] 初回接続時にペアリング UI が表示されることを確認
  - Mac 側にダイアログが表示された
- [x] 承認後に Service/Characteristic 探索が成功することを確認
- [x] `Received message` まで到達することを確認

### フェーズ 3：ボンディング再接続テスト

- [x] 2 回目以降の接続で再ペアリング不要であることを確認
- [x] iPhone 側でアプリ再起動後も再接続できることを確認
- [x] Mac 再起動後にも再接続できることを確認

### フェーズ 4：異常系テスト

- [x] ペアリング拒否時に接続失敗ログが残ることを確認
- [x] ペアリング情報削除後に初回と同じ手順で再ペアリングできることを確認

### 完了条件

- [x] 非暗号化では `read` / `notify` が通らない
- [x] ペアリング承認後は `read` / `notify` が成功する
- [x] 再接続時に期待どおりボンディングが再利用される

---

## 次のプロジェクト：スライド支援（PDF プレビューリモコン）

方針: BLE を使って iPhone から Mac の PDF プレビューのページ送りをリモート操作する。

### 実装方針

- **方法**: キーボードイベント送信（CGEvent API）で PageDown/PageUp キーをシミュレート
- **対応アプリ**: Preview.app のほか、Keynote / PowerPoint など矢印キー対応アプリ全般対応予定
- **UIフロー**:
  - iPhone: 「前ページ」「次ページ」ボタンで BLE コマンド送信
  - Mac: BLE コマンド受け取り → CGEvent で キーボード入力を発火
  - 通信は既存の暗号化ペアリング リンク上で実行

### 初回セットアップ時の注意

- macOS の仕様により、CGEvent でキー入力を送るにはアクセシビリティ権限が必要
- 設定場所: システム設定 → プライバシーとセキュリティ → アクセシビリティ
- `SlidePeripheral`（必要に応じて `Xcode` も）を追加して ON にする
- 権限付与後はアプリを再起動してから再テストする
- Bluetooth 設定で「接続済み」と表示されていても、アプリ側の GATT 権限（暗号化必須 read/write/notify）が満たされているかは別観点で確認する

### 実装タスク

#### Phase 1: Mac Peripheral 側の拡張

- [x] BLE コマンドタイプの定義（"prev", "next" など）
- [x] Characteristic に write-without-response を追加（Mac の Peripheral が iPhone からコマンド受け取り用）
- [x] コマンド受信ハンドラーを実装
- [x] CGEvent でキーボード入力をシミュレート（PageDown / PageUp）

#### Phase 2: iPhone Central 側の UI 追加

- [x] ContentView に「前」「次」ボタンを追加
- [x] ボタンタップで Mac に BLE コマンド送信
- [x] 送信結果（成功/失敗）をログ表示

#### Phase 3: 実機テスト

- [x] Mac / iPhone 両アプリのビルドが通ることを確認
- [x] Preview.app を開いて PDF を表示
- [x] iPhone ボタンでページ送り操作が効くことを確認

#### Phase 4: 完成条件

- [x] Mac 最前面に Preview.app がある時、iPhone から確実にページ送りが可能
- [x] ボタン連打時のキュー処理を確認（複数コマンドが正しく順序実行される）
- [x] エラーハンドリング（受信失敗時など）をログで可視化

残り 1 項目（エラーハンドリング可視化）の最短確認手順:

1. 正常状態で 1 回 `Next` を押し、通常ログ（送信/受信/書き込み ACK）が出ることを確認
2. iPhone 側 Bluetooth を OFF にして `Next` を押し、送信不能ログ（未接続または書き込みエラー）が出ることを確認
3. iPhone 側 Bluetooth を ON に戻して再接続し、再び `Next` が正常動作することを確認
4. Mac 側アクセシビリティを一時的に OFF にして `Next` を押し、`Cannot post keyboard event: Accessibility permission is required` が出ることを確認
5. アクセシビリティを ON に戻し、アプリ再起動後に `Next` が復帰することを確認

実施メモ（2026-05-17）:

- 手順 2 を確認済み: iPhone 側 Bluetooth を OFF にした状態で `Next` を押し、`Cannot send command: Bluetooth is not powered on` を確認
- 手順 3 を確認済み: iPhone 側 Bluetooth を ON に戻して `Start Scan` で再接続後、`Next` が正常動作することを確認
- 手順 4 を確認済み: Mac 側アクセシビリティを OFF にした状態で `Next` を押し、`Cannot post keyboard event: Accessibility permission is required` を確認
- 手順 5 を確認済み: アクセシビリティを ON に戻してアプリ再起動後、`Next` の正常動作復帰を確認

判定基準（チェックを [x] にしてよい条件）:

- 異常時に iPhone または Mac のいずれかで失敗理由が明確なログとして見える
- 復旧操作（Bluetooth 再 ON / 権限再 ON）後に正常動作へ戻る

---

## プロジェクトの場所（リポジトリルート基準）

```
./
├── SlidePeripheral/
│   ├── project.yml
│   ├── SlidePeripheral.xcodeproj  ← Xcode で開く
│   └── Sources/SlidePeripheral/
│       ├── SlidePeripheralApp.swift
│       └── ContentView.swift
├── SlideRemote/
│   ├── project.yml
│   ├── SlideRemote.xcodeproj  ← Xcode で開く
│   └── Sources/SlideRemote/
│       ├── SlideRemoteApp.swift
│       └── ContentView.swift
└── README.md
```

---

## 明日の再開手順

### Mac 側を開く

```sh
open SlidePeripheral/SlidePeripheral.xcodeproj
```

Xcode で Scheme: `SlidePeripheral`、実行先: `My Mac` を選んで Run。

### iPhone 側を開く

```sh
open SlideRemote/SlideRemote.xcodeproj
```

iPhone を USB 接続 → ロック解除 → Xcode で実行先を iPhone に変更して Run。

### project.yml を変更した場合は再生成が必要

```sh
cd SlidePeripheral && xcodegen generate
cd ../SlideRemote && xcodegen generate
```

任意の場所から実行する場合（Git 管理向け）:

```sh
cd "$(git rev-parse --show-toplevel)"
open SlidePeripheral/SlidePeripheral.xcodeproj
open SlideRemote/SlideRemote.xcodeproj
cd SlidePeripheral && xcodegen generate
cd ../SlideRemote && xcodegen generate
```

補足（Scheme 再発防止）:
- `SlidePeripheral/project.yml` に `schemes` を明示し `shared: true` を設定済み
- 再生成後に `SlidePeripheral.xcodeproj/xcshareddata/xcschemes/SlidePeripheral.xcscheme` が存在することを確認

---

## 環境メモ

- Xcode: 26.5 (17F42)
- macOS: 26.4.1
- iOS SDK: 26.5（ダウンロード済み）
- iPhone SE: iOS 26.2.1 (23C71)
- `xcode-select -p` → `/Applications/Xcode.app/Contents/Developer`
- XcodeGen: 2.45.4

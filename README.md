# Echo Show 5（第1世代・第2世代）MuseRooms セットアップ・バックアップ

Amazon Echo Show 5（**第1世代 `H23K37` / `checkers`**・**第2世代 `C76N8S` / `cronos`**）に **LineageOS 18.1** と [muserooms/android](https://github.com/muserooms/android)（MuseRooms）を導入するための **Windows 11 自動化スクリプト**、**HTML 手順書**、および **`imozuru` 調査記録** のバックアップです。

## 対応機種と差分

| 項目 | 第1世代（2019） | 第2世代（2021） |
| --- | --- | --- |
| モデル番号 / コードネーム | `H23K37` / `checkers` | `C76N8S` / `cronos` |
| アンロックツール | `amonet-checkers`（[XDA](https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-1st-gen-2019-checkers.4762900/)） | `amonet-cronos` v2.0.1以降（[XDA](https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-2nd-gen-2021-cronos.4772596/)） |
| LineageOS 18.1 | `v0.9`（SHA-256: `7ec3016e...`） | `v0.6`（SHA-256: `45f5464c...`） |
| ミュートボタン定義 | `gating.kl`（`key 116 WAKEUP`） | `gpio-privacy-button.kl`（`key 116 WAKEUP`） |
| MuseRooms APK / Step 3〜6 | 共通 | 共通 |

※ `setup-muserooms.ps1` 起動時に `[1] 第1世代` / `[2] 第2世代` を選択でき（`-Gen 1` / `-Gen 2` 引数にも対応）、選択内容は `progress.json` に保存されます。Step 2 では TWRP の `device:<codename>` を照合し、別機種 ROM の誤書き込みを防ぎます。

## スクリーンショット

### Windows 11 セットアップウィザード（`setup-muserooms.ps1`）

世代選択（第1世代 `H23K37` / 第2世代 `C76N8S`）、メインメニュー、USB 接続モードの自動判定、機種コード一致ガード、および安全に中断できる確認プロンプトの表示イメージです。

![Windows 11 セットアップウィザードの表示イメージ](docs/images/wizard-menu.png)

### HTML 手順書（`muserooms-setup-guide.html`）

OS 切替（Windows / Mac / Linux）、進捗チェックリスト、ワンクリック「コピー」ボタン付きの手順書です。

![HTML 手順書のトップ画面](docs/images/guide-top.png)

![HTML 手順書のコマンドブロック（Phase 4）](docs/images/guide-commands.png)

### `imozuru` 調査レポート（`digest.html`）

引用照合済みの Lv1〜Lv3 解説レポートと調査記録です。

![imozuru 調査レポート digest.html](docs/images/digest-report.png)

## ファイル構成

| パス | 内容 |
| --- | --- |
| `win11-muserooms-installer/run.bat` | Windows 11 用起動バッチ（`-ExecutionPolicy Bypass` 付きで PowerShell を起動） |
| `win11-muserooms-installer/setup-muserooms.ps1` | 対話式セットアップウィザード（UTF-8 BOM / CRLF、Windows PowerShell 5.1 互換） |
| `win11-muserooms-installer.zip` | 上記インストーラーの配布用 ZIP |
| `muserooms-setup-guide.html` | OS 切替（Windows / Mac / Linux）・ワンクリックコピー・進捗チェックリスト付き HTML 手順書 |
| `digest.html` / `report.html` | `imozuru` による Lv1〜Lv3 解説レポート・引用照合済み抜き書き |
| `map.md` / `log.md` / `extracts.json` / `digest.json` / `queries.jsonl` / `fetch-log.jsonl` | 探索マップ・作業ログ・引用台帳・検索/取得記録 |

## Windows 11 での使い方

1. `win11-muserooms-installer.zip` を展開（または `win11-muserooms-installer/` フォルダを使用）。
2. **`run.bat`** をダブルクリックして起動します。
3. 画面の案内に沿って進めます。進捗は `C:\echo-muserooms\progress.json`、ログは `C:\echo-muserooms\setup.log` に保存されるため、中断しても次回起動時に続きから再開できます。

### ウィザードの工程

- **Step 0**: PC 環境チェック & 自動構築（`winget` で Python 3.12 / Git / Platform-Tools、見つからない場合は Google 公式 `platform-tools-latest-windows.zip` を自動 DL。Google USB Driver の登録確認 & `android_winusb.inf` の展開）
- **Step 1**: 本体確認（`H23K37`）・OTA 遮断確認・`amonet-checkers` ZIP 検出・`fastbrick.bat` 起動（`YES` 完全一致で続行 / `n`・Enter で安全に中断）
- **Step 2**: LineageOS 18.1 v0.9（`checkers`）自動 DL・公式 SHA-256（`7ec3016e...`）検証・TWRP 自動書き込みまたは ADB Sideload・**Wi-Fi 国コード `JP` 固定 & 第1世代用 `gating.kl` 自動反映**・再起動
- **Step 3**: LineageOS 初期設定 & USB デバッグ有効化、`ro.lineage.version` / 国コード / `bluetooth_le` 確認
- **Step 4**: MuseRooms 最新署名済み APK & `SHA256SUMS` 自動 DL・検証・`adb install -r -g`・オーバーレイ権限付与・起動
- **Step 5**: `gadgets.muse.ai` の SDK トークン登録（公式 `set-sdk-token.ps1`）、**位置情報（Location）自動確認 & ON 切替**、スマホ Muse アプリでの BLE ペアリング案内（Wi-Fi 一覧に何が出るか・異常時対処を含む）
- **Step 6（任意）**: キオスク化（公式 `setup-kiosk.ps1`）
- **`[d]`**: USB / Fastboot / Google USB Driver 診断 & トラブル対処メニュー

## 主な改善・実機検証済みの対処（setup-muserooms.ps1）

- **`adb` / `fastboot` 自動検出 & フォールバック**: `winget` の配置先（`%LOCALAPPDATA%\Microsoft\WinGet\Packages\Google.PlatformTools*`）を含めて探索し、未導入なら `C:\echo-muserooms\platform-tools` へ自動ダウンロード・展開します。
- **PowerShell 5.1 の stderr 誤停止対策**: `$ErrorActionPreference = "Stop"` 環境で `adb devices -l` の通常起動メッセージ（`* daemon not running...`）がエラー扱いにならないよう、呼び出し中のみ `Continue` に切り替えています。
- **USB 接続状態のリアルタイム自動判定（`Get-EchoUsbState`）**: 1.5 秒ごとに `adb`・`fastboot`・PnP デバイスを自動監視し、状態が変わったときだけ **「現在の状態 → すること → 最終行に待機案内 / 操作キー（`d` / `s` / `q`）」** の順で表示します。期待するモードになれば通知音とともに自動で次へ進みます。
- **安全に中断できる確認プロンプト**: `Confirm-ExactWord`（`fastbrick.bat` 起動前・LineageOS 書き込み前）で `[続行: YES / 安全に中断: n または Enter]` を明示し、`n` / `no` / `q` / `quit` / `cancel` / 空 Enter で即中断します。
- **ワイヤレス ADB 回避の案内**: LineageOS 起動後に USB 接続音が鳴らない場合、「開発者向けオプション」のワイヤレスデバッグ / ネットワーク経由の ADB（`adb connect <IP:ポート>`）でもそのまま進められる旨を待機ヒントに表示します。
- **ペアリング前の位置情報チェック & Wi-Fi 一覧案内**: Step 5 で `location_mode` を確認し、OFF（`0`）なら ADB から ON に切り替える確認を出します。正常時に自宅 Wi-Fi の SSID 一覧が表示されること、および「その他」しか出ないときに位置情報を OFF → ON する対処法を案内します。

## よくあるトラブルと対処

| 症状 | 対処 |
| --- | --- |
| デバイスマネージャーで「ほかのデバイス > Android」に黄色い `！` が出る | メインメニューまたは待機中に **`d`** を押し、**方法 1**（一覧から選択 → `C:\echo-muserooms\usb_driver\android_winusb.inf` → `Android Bootloader Interface`）または **方法 2**（[Zadig](https://zadig.akeo.ie/) で `WinUSB`）を適用します。 |
| `fastboot devices` が「認識されません」と出る | PowerShell の `PATH` 未設定です。`C:\echo-muserooms\platform-tools\fastboot.exe devices` のようにフルパスで実行するか、スクリプト内の **`[d]`** 診断を使ってください。 |
| `FASTBOOT` 中なのに TWRP (`recovery`) 待ちになる | 電源と USB を両方抜いて画面を消し、「音量 ＋」ボタンだけを押しながら電源アダプターを挿して TWRP 画面にしてから USB 接続してください（未アンロックなら `q` で終了し Step 1 の `fastbrick.bat` を実行）。 |
| LineageOS 起動後に USB 接続音が鳴らず `未接続` になる | 「開発者向けオプション」の **ワイヤレスデバッグ**（または LineageOS の **ネットワーク経由の ADB**）を ON にして、同じ Wi-Fi 上の PowerShell から `adb connect <IP:ポート>` を実行してください。 |
| ペアリング時、スマホ側の Wi-Fi 一覧に「その他」しか出ない／「プロキシ経由でAPIに接続できません」と出る | **正常時は自宅 Wi-Fi の SSID 一覧が表示**され、そのまま選択して続行できます。「その他」しか出ない場合は、Echo Show 5 の **「設定 > 位置情報」を一度 OFF → ON** に切り替えてやり直してください（`setup-muserooms.ps1` の Step 5 でも自動確認します）。あわせて `adb shell "cmd wifi get-country-code; date; ping -c 2 api.muse.ai"` で国コード `JP`・日時・疎通を確認できます。 |
| 「Hey Muse」が反応しにくい | 日本語の「ミューゼ」ではなく、英語寄りに「**ヘイ・ミューズ**」と区切ってはっきり発音すると検知しやすくなります。 |

## 参考リンク

- [muserooms/android](https://github.com/muserooms/android) / [muserooms/echo（日本語 setup.md）](https://github.com/muserooms/echo/blob/main/docs/ja/setup.md)
- [amazon-oss/releases: lineage-18.1-checkers-v0.9](https://github.com/amazon-oss/releases/releases/tag/lineage-18.1-checkers-v0.9)
- [XDA: amonet-checkers（第1世代アンロック）](https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-1st-gen-2019-checkers.4762900/)
- [Muse SDK Tokens](https://gadgets.muse.ai/settings/sdk-tokens)

## 注意

- 外部サイトから保存した生テキスト（`sources/`）は再配布防止のため `.gitignore` で除外しています。
- 実機へのブートローダー解除・OS 書き換えは自己責任で行ってください。アンロック完了まで Fire OS を Wi-Fi につないで通常起動しないでください。

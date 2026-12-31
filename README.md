# Echo Show 5（第1世代 / H23K37 / checkers）MuseRooms セットアップ・バックアップ

Amazon Echo Show 5（第1世代・`H23K37` / `checkers`）に LineageOS 18.1（v0.9）と [muserooms/android](https://github.com/muserooms/android)（MuseRooms）を導入するための Windows 11 自動化スクリプト、HTML 手順書、`imozuru` 調査記録のバックアップです。

## 主なファイル

- **`win11-muserooms-installer/`**
  - `run.bat` — Windows 11 用起動バッチ（ダブルクリックで実行）
  - `setup-muserooms.ps1` — 対話式セットアップウィザード（UTF-8 BOM / CRLF、PowerShell 5.1 互換）
    - Step 0: PC 環境チェック & 自動構築（`winget`: Python / Git / Platform-Tools、Google USB Driver チェック・展開）
    - Step 1: 本体確認・`amonet-checkers` 検出・`fastbrick.bat` 起動
    - Step 2: LineageOS 18.1 v0.9 自動 DL・SHA-256 検証・書き込み・JP 国コード固定 & `gating.kl`
    - Step 3: USB デバッグ有効化・状態確認
    - Step 4: MuseRooms 最新署名済み APK 自動 DL・SHA-256 検証・インストール
    - Step 5: SDK トークン登録 & Muse ペアリング案内
    - Step 6: （任意）キオスク化（`setup-kiosk.ps1`）
    - `[d]`: USB / Fastboot / Google USB Driver 診断 & トラブル対処
- **`win11-muserooms-installer.zip`** — 上記インストーラーの配布用 ZIP
- **`muserooms-setup-guide.html`** — OS 切替（Windows / Mac / Linux）・ワンクリックコピー・進捗チェックリスト付き HTML 手順書
- **`digest.html` / `report.html` / `map.md` / `log.md` / `extracts.json` / `digest.json` / `queries.jsonl` / `fetch-log.jsonl`** — `imozuru` 調査レポートと引用照合記録

## 注意

- 外部サイトから保存した生テキスト（`sources/`）は再配布防止のため `.gitignore` で除外しています。
- 実機へのブートローダー解除・OS 書き換えは自己責任で行ってください。

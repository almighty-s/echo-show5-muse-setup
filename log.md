# log: Echo Show 5 第1世代に Muse を入れる方法

- 2026-12-30: Gear 1 探索開始。0周目の検索（日・英4クエリ）を実施。
- 0周目:
  - 媒体は GitHub・XDA Forums・2026年12月公開の日本語個人記録（Zenn / Qiita / note）。
  - 方式は「LineageOS 18.1 + echo-muse」系と「TECHO5 (Alpine Linux) + hey-muse」系の2系統。
  - 6本を `fetch.py` で保存（すべて OK）。
- 1周目:
  - `qiita-kurenai-taka-checkers.md` と `hey-muse-readme.md` のリンクから `nuitsjp/echo-muse`・`Kurenai-Taka/echo-muse`・`TECHO5 getting-started.md`・`zenn-nuits-giteki.md`・`zenn-optimisuke-mac.md` を取得（5本 OK）。
  - `https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-1st-gen-2019-checkers.4762900/` は `fetch.py` で HTTP 403 Forbidden のため取得失敗（`queries.jsonl` の `deadends` に記録）。
  - 反証・失敗事例の検索（R5・2クエリ）を実施。LK バージョン依存、BLE パッチ0017 の自前ビルド必須、ハードウェアミュート非動作、ウェイクワード発音、USB ケーブル問題を確認。
- 停止判断:
  - 全5論点に原文の行番号と短い引用が付いた（停止条件1）。
  - Gear 1 の検索役相当の回数上限（4回）に到達（停止条件3も併用）。
  - 次は `extracts.json`・`digest.json` を作成し、`report.py` と `digest.py` で機械照合する。

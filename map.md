# map: Echo Show 5 第1世代に Muse を入れる方法

問い: Amazon Echo Show 5（第1世代・H23K37・checkers）に Meta の AI エージェント Muse を導入する方法・手順・前提条件・失敗ポイント・第2世代向け手順との違いは何か。
題: Echo Show 5初代にMuse導入
読み: あまぞん えこー しょー ご だいいちせだい みゅーず いれる ほうほう
最初の検索語: "Echo Show 5" "muse" / "Echo Show 5" 1st gen muse install / "Echo Show 5" "checkers" muse / Amazon Echo Show 5 第一世代 muse 入れる

## 調査の論点
- [x] この分野の知見はどこに集まっているか（媒体・言語圏） — `qiita-kurenai-taka-checkers.md:215-229`、`note-noz-app-hey-muse.md:111-115`、`echo-muse-readme.md:3-13`、`hey-muse-readme.md:7-14`
- [x] 第1世代（checkers / H23K37）に Muse を入れる主な方式は何種類あるか（LineageOS + echo-muse と Linux/TECHO5 + hey-muse の比較） — `qiita-kurenai-taka-checkers.md:52-58`、`note-noz-app-hey-muse.md:47-51`、`hey-muse-readme.md:66`
- [x] ブートローダー解除・OS導入・Muse連携の具体的手順と必要なツール・環境は何か — `qiita-kurenai-taka-checkers.md:95-134`、`echo-muse-readme.md:37-87`、`note-noz-app-hey-muse.md:77-83`、`techo5-getting-started.md:70-77`
- [x] どこで失敗するか（ブートローダー/ファームウェア制限・OS/PC環境・第2世代との差分・文鎮化リスク） — `qiita-kurenai-taka-checkers.md:70-85`、`qiita-kurenai-taka-checkers.md:136`、`qiita-kurenai-taka-checkers.md:167`、`qiita-kurenai-taka-checkers.md:197`、`hey-muse-readme.md:90-91`
- [x] 元になった一次資料・リポジトリ（echo-muse / hey-muse / TECHO5 / amonet / XDA）はどれか — `qiita-kurenai-taka-checkers.md:219-229`、`note-noz-app-hey-muse.md:111-115`

## 用語
- Echo Show 5 第1世代（`H23K37` / `checkers`）— `techo5-getting-started.md:18`、`echo-muse-kurenai-readme.md:9`
- Echo Show 5 第2世代（`C76N8S` / `cronos`）— `techo5-getting-started.md:17`、`echo-muse-readme.md:5`
- Muse（Meta のパーソナル AI エージェント・`muse-gadget-sdk`）— `echo-muse-readme.md:5`、`hey-muse-readme.md:3`
- echo-muse（LineageOS 18.1 上の Android ネイティブ実装）— `echo-muse-readme.md:5`
- TECHO5 / hey-muse（Alpine Linux + Go デーモン方式）— `note-noz-app-hey-muse.md:47-51`、`hey-muse-readme.md:7-9`
- amonet / fastbrick（ブートローダー解除ツール）— `qiita-kurenai-taka-checkers.md:70-76`、`qiita-kurenai-taka-checkers.md:225`
- パッチ0017（BLE 有効化パッチ）— `qiita-kurenai-taka-checkers.md:85`、`zenn-nuits-giteki.md:171`
- gating（第1世代のマイクミュートボタン入力デバイス名）— `qiita-kurenai-taka-checkers.md:136`、`echo-muse-kurenai-readme.md:9`

## 人
- nuits_jp — echo-muse・muse-gadget-android 作者（Zenn / GitHub）
- kurenai-taka — Echo Show 5 第1世代での echo-muse 再現・フォーク作者（Qiita / GitHub）
- wobsoriano — hey-muse 作者（GitHub）
- HuskerMinion — TECHO5 作者（GitHub）
- noz_app — Echo Show 5 第1世代での Linux / hey-muse 導入記録（note）
- R0rt1z2 — amonet 作者（GitHub / XDA）

## 媒体
- GitHub — https://github.com/nuitsjp/echo-muse / https://github.com/Kurenai-Taka/echo-muse / https://github.com/wobsoriano/hey-muse / https://github.com/HuskerMinion/techo5 / https://github.com/R0rt1z2/amonet
- XDA Forums — https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-1st-gen-2019-checkers.4762900/
- Zenn — https://zenn.dev/nuits_jp/articles/2026-12-19-echo-show-5-muse / https://zenn.dev/nuits_jp/articles/2026-12-18-echo-show-5-lineageos-giteki
- Qiita — https://qiita.com/kurenai-taka/items/03c8ab861d6cd70edd7c
- note — https://note.com/noz_app/n/nefff0f6cc9e8

## 原文（sources/）
| 論文・資料 | ファイル | 元の URL | どこから来たか（周・動き） |
|---|---|---|---|
| 〔本人〕測定あり・AI 補助 Echo Show 5（第1世代）echo-muse 導入記録 | qiita-kurenai-taka-checkers.md | https://qiita.com/kurenai-taka/items/03c8ab861d6cd70edd7c | 0周目・検索 |
| 〔本人〕Echo Show 5 第2世代 echo-muse 元記事 | zenn-nuits-echo-muse.md | https://zenn.dev/nuits_jp/articles/2026-12-19-echo-show-5-muse | 0周目・検索 |
| 〔本人〕Echo Show 5 第1世代 Linux/hey-muse 導入記録 | note-noz-app-hey-muse.md | https://note.com/noz_app/n/nefff0f6cc9e8 | 0周目・検索 |
| 〔公式〕hey-muse docs/muse.md | hey-muse-docs-muse.md | https://raw.githubusercontent.com/wobsoriano/hey-muse/muse/docs/muse.md | 0周目・検索 |
| 〔公式〕hey-muse README.md | hey-muse-readme.md | https://raw.githubusercontent.com/wobsoriano/hey-muse/muse/README.md | 0周目・検索 |
| 〔公式〕TECHO5 README.md | techo5-readme.md | https://raw.githubusercontent.com/HuskerMinion/techo5/main/README.md | 0周目・検索 |
| 〔公式〕echo-muse README.md | echo-muse-readme.md | https://raw.githubusercontent.com/nuitsjp/echo-muse/main/README.md | 1周目・後ろへ |
| 〔公式〕Kurenai-Taka/echo-muse README.md | echo-muse-kurenai-readme.md | https://raw.githubusercontent.com/Kurenai-Taka/echo-muse/main/README.md | 1周目・後ろへ |
| 〔公式〕TECHO5 getting-started.md | techo5-getting-started.md | https://raw.githubusercontent.com/HuskerMinion/techo5/main/docs/getting-started.md | 1周目・後ろへ |
| 〔観察〕LineageOS と技適の検討（第2世代対象） | zenn-nuits-giteki.md | https://zenn.dev/nuits_jp/articles/2026-12-18-echo-show-5-lineageos-giteki | 1周目・後ろへ |
| 〔本人〕Mac だけでの導入記録（第2世代対象） | zenn-optimisuke-mac.md | https://zenn.dev/optimisuke/articles/echo-show-5-mac-echo-muse | 0周目・検索 |

## 次の手がかり
- XDA の checkers アンロック手順詳細（HTTP 403 で自動取得不可） — ブラウザまたは手動保存で最新 LK 対応表を確認
- TECHO5 の `docs/show-quick-start.md` — 第1世代を `slot a` に入れる具体的コマンド確認
- `github.com/facebookincubator/muse-gadget-sdk` — Meta 公式の規約・仕様変更確認

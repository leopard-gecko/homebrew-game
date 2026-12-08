# Rogue for macOS — 完全ローカルRelease準備 第4段階

第3段階でMac mini M4上に生成した **GUI ZIPとCUI tar.gzをそのまま使用**して、GitHub Releaseの**非公開下書き**を準備します。ビルドの再実行、GitHub Actions、Artifactsのダウンロードは不要です。既存のGUI/CUIランチャー、ゲーム、配布文書の内容は変更しません。

## 最初に確認すること

1. `Build_Rogue_for_macOS_Local.command`（第3段階）が正常終了し、GUI/CUI両方の成果物があること。
2. **`homebrew-game` リポジトリの標準ブランチに、配布物を作ったものと同じソースを反映しておくこと。** この確認はドラフト作成時に行います。第1～4段階の追加スクリプト、GUIアセット、`gui/build/` の重要ファイル、`gui/docs/` 全体、CUIランチャーとFormulaを含みます。GitHubにあるファイルと1バイトでも違えば、タグを誤ったソースに紐づけないよう中止します。ZIPから展開したフォルダでも利用できます（`.git` は不要です）。
3. Macで `python3`、`ruby`、`ditto`、`codesign` などのツールが使えること。
4. GitHubで下書きを作るときだけ、GitHub CLI（`brew install gh`）と `gh auth login` が必要です。GitHubリポジトリへの書込み権限も必要です。

## 実行手順

最初は、ネットワークやGitHubへの変更を伴わない検証を勧めます。

```bash
bash Prepare_Rogue_for_macOS_Local_Release.command --dry-run
```

成功したら、Finderで `Prepare_Rogue_for_macOS_Local_Release.command` を**ダブルクリック**してください。これにより最新の `Local_Stage3_日時/` を検証し、GitHub上のソースと照合した後、**確認のため `v0.67` などのタグ名を入力**すると非公開Release下書きを新規作成します。バージョン番号は常に `gui/Info.plist` に従います。

ターミナルからの実行もできます。

```bash
# 指定した第3段階の結果を使って、ローカル検証・準備のみ
bash Prepare_Rogue_for_macOS_Local_Release.command --build "$HOME/Downloads/Rogue_for_macOS_Builds/Local_Stage3_YYYYMMDD_HHMMSS" --dry-run

# 最新の第3段階の結果からGitHubの非公開Release下書きを新規作成（要確認入力）
bash Prepare_Rogue_for_macOS_Local_Release.command

# 対話確認なし。自動処理に組み込む場合にのみ使用
bash Prepare_Rogue_for_macOS_Local_Release.command --yes
```

引数を省略した場合は**最も新しい第3段階のフォルダ**を選択します。最新のフォルダが未完了なら停止し、古い成果物へ勝手に戻りません。

## 検査内容と保存先

- 第3段階の完了ログと第1段階の固定ソース・SHA-256検証
- GUI ZIPの破損検査、Universalゲーム10本、macOSコード署名、版数
- GUI ZIPに同梱したHTML・ライセンス20ファイルと `gui/docs/` 内の配布対象文書の内容一致（`gui/docs/README.md` は配布対象外）
- CUI tar.gzの4ファイル、内容、実行権限、GUI版との版数一致
- ローカル配布物2点のSHA-256、Formula構文検査
- **GitHub下書き作成時のみ：** 標準ブランチの現在のコミットと、配布に関係するローカルソースのGitオブジェクトSHAの照合、既存タグ・Releaseの重複確認

保存先は、選択した第3段階のビルドフォルダの `release-ready/` です。同名がある場合は `release-ready_2/` のように別のフォルダを使用し、既存ファイルを上書きしません。

```text
Local_Stage3_YYYYMMDD_HHMMSS/
├── stage1/                  （第3段階で生成済み）
├── stage2/dist/             （GUI・CUIの完成品）
├── release_stage4_日時.log （第4段階の処理ログ）
└── release-ready/
    ├── Rogue_for_macOS_Universal.zip
    ├── rogue-mac-0.67.tar.gz
    ├── SHA256SUMS
    ├── rogue-mac.rb
    ├── RELEASE_NOTES.md
    └── release_metadata.json
```

GitHubへ登録するのは `Rogue_for_macOS_Universal.zip`、`rogue-mac-0.67.tar.gz`、`SHA256SUMS`、`rogue-mac.rb` の4ファイルです。`RELEASE_NOTES.md` は下書き本文に使います。

## 安全上の仕様

- `--dry-run` は **完全ローカル**で、GitHubに接続しません。
- 通常実行でも**GitHub Actionsは使いません**。GitHubに接続するのは、ソース一致確認とReleaseの非公開下書き作成時だけです。
- 下書き作成は `gh release create ... --draft` のみで行い、**公開操作は一切自動化しません**。
- **同じタグが存在する場合や、同名のRelease（公開済み・下書き）が存在する場合は停止**します。既存のReleaseを更新・上書き・削除しません。
- GitHub標準ブランチのコミットが検査中に動いた場合も停止します。
- リポジトリ内の `rogue-mac.rb` は自動更新しません。**公開後に** `release-ready/rogue-mac.rb` を手動反映してください。
- GUIは引き続きアドホック署名です。Developer ID署名・Apple公証は行いません。

最終的には、[GitHubのReleases画面](https://github.com/leopard-gecko/homebrew-game/releases) から下書きを確認し、問題がなければ**Publish release** を手動で実行します。

## 既存の方式との関係

第1～3段階のローカルビルドスクリプトと、以前のGitHub Actions用ビルド・Release準備スクリプトは今回変更していません。第4段階は別の `.command` と検証スクリプトを追加する方式です。ローカルの第3段階からReleaseを作るときは、**`Prepare_Rogue_for_macOS_Local_Release.command`** を使用してください。名前の似た旧 `Prepare_Rogue_for_macOS_Release.command` はGitHub Actionsの実行番号を前提とするため、今回の用途には使いません。

## macOSで生成したCUI tar.gzの検証（2026-12-08修正）

macOSの標準 `tar` は、ファイルに拡張属性が付いていると、見えない `._`（AppleDouble）メタデータをアーカイブに同梱することがあります。
その場合、`tar -tzf` では4ファイルと表示されても、Pythonの `tarfile` では5ファイル以上として扱われ、旧版の第4段階は停止しました。

修正版は、**配布する4ファイルが必ず存在し、内容がソースとバイト単位で一致すること**を維持したまま、4ファイルに対応する正規のAppleDoubleメタデータのみを許容します。
不審なファイルや重複、破損、内容の不一致は引き続きエラーになります。`prepare-release.py` も同じ扱いにしました。
今後新しく作成するCUI tar.gzでは、macOSの `tar` のメタデータ同梱を抑止します。

すでに第3段階で作成した `Local_Stage3_...` の成果物を再ビルドする必要はありません。第4段階のソースファイルを差し替えた後に `--dry-run` から再試行してください。

## 非公開Release下書きが作成されない場合（2026-12-08追記）

`--dry-run` はローカルの配布物を検証するだけです。**GitHubへの認証、標準ブランチとのソース照合、Release登録は行いません。** したがって、`--dry-run` の成功だけではReleaseの下書きは作成されません。

通常実行では次の条件をすべて満たす必要があります。

1. GitHub CLI `gh` が導入済みで、`gh auth login` で認証済みであること。Finder経由の起動に備え、`/opt/homebrew/bin` と `/usr/local/bin` を検索PATHへ追加しています。
2. 第1～4段階で新規作成・変更したスクリプトを含む、検証対象の全ソースがGitHubの標準ブランチ（`master`）に反映されていること。未反映のファイルがあれば名称を表示して停止します。ソース照合を省略して古いコミットにタグを付けることはしません。
3. 同名のタグやReleaseがまだ存在しないこと。
4. 画面に表示されるタグ名を正確に入力して、下書き作成を明示的に承認すること。

**ログ**：利用した `Local_Stage3_日時/` 内の最新の `release_stage4_日時.log` を確認してください。

以前のスクリプトには、終了時の後片付けによって**本来のエラー終了コードが失われ、成功したように表示される**不具合がありました。修正版では失敗時の終了コードをそのまま返し、下書きの作成・確認に成功した場合だけ成功メッセージを表示します。

**GitHubへのソース反映が必要な場合**：このZIPをGitHubにアップロードするだけではなく、ZIPを展開したソース一式の変更・追加ファイルを `leopard-gecko/homebrew-game` の `master` にコミットしてください。GitHubの接続や権限に問題があれば、別途 `gh auth status`、`gh repo view leopard-gecko/homebrew-game` で確認できます。ソースの反映前に、Release下書きの作成を強行することはありません。

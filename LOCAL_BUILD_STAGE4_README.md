# Rogue for macOS — ローカルRelease準備

**Macで作成・動作確認済みのGUI ZIPとCUI tar.gz** から、GitHub Releaseの**非公開下書き**を作成します。GitHub ActionsやArtifactsは使用しません。既存タグ・Releaseの上書き、公開操作、Homebrew Formulaの自動コミットも行いません。

## 事前準備

1. `Build_Rogue_for_macOS_Local.command` でローカルビルドを完了し、GUI/CUIの動作を確認します。
2. 使用したローカルソースと**同じファイル内容**をGitHubの `leopard-gecko/homebrew-game` 標準ブランチ（現在は `master`）へ反映します。特に配布関連のビルドスクリプトと `gui/docs/` の文書を忘れないでください。
3. Terminalで `gh auth status` が成功することを確認します。必要なら `brew install gh` と `gh auth login` を実行します。
4. 同じ版数のタグやReleaseがまだないことを確認します。

## 実行

Finderで **`Prepare_Rogue_for_macOS_Local_Release.command`** をダブルクリックします。ターミナルからは次のように実行できます。

```bash
# GitHubへの書き込み・照合をせず、ローカルの成果物を検査する
bash Prepare_Rogue_for_macOS_Local_Release.command --dry-run

# GitHubソースを検査し、確認後に非公開Release下書きを作成
bash Prepare_Rogue_for_macOS_Local_Release.command

# 使用するビルドフォルダを明示する
bash Prepare_Rogue_for_macOS_Local_Release.command \
  --build "$HOME/Downloads/Rogue_for_macOS_Builds/Local_Stage3_YYYYMMDD_HHMMSS"
```

通常は最新の `Local_Stage3_*` を使います。最新が未完了・失敗の場合は、古い成果物へ自動切替せず停止します。必要なときだけ `--build` を指定してください。

実際に登録する場合は画面の確認後、表示された**タグ名（例：`v0.67`）を正確に入力**します。非公開下書きの作成後、[GitHub Releases](https://github.com/leopard-gecko/homebrew-game/releases) で内容を確認し、問題がなければ手動で **Publish release** を実行します。

## 出力先と添付する内容

`~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/release-ready/` に保存します。既存のフォルダがあれば `release-ready_2/` のように別名を使います。

```text
release-ready/
├── Rogue_for_macOS_Universal.zip
├── rogue-mac-0.67.tar.gz
├── SHA256SUMS
├── rogue-mac.rb                 （更新候補）
├── RELEASE_NOTES.md             （下書き本文）
└── release_metadata.json        （版数・ソース情報）
```

GitHub ReleaseにはZIP、tar.gz、SHA256SUMS、Formula案の4ファイルを添付します。完成済みの第3段階ビルドを**再コンパイルする必要はありません**。公開後、更新候補の `rogue-mac.rb` を手動でリポジトリへ反映します。

## 実行前の検証

- 第1段階のarm64・x86_64両アーカイブ、固定コミットとチェックサム
- GUI ZIP再展開後の10本のUniversal Binary、アプリ構造・コード署名
- HTMLとライセンス文書のファイル名・内容の一致
- CUI tar.gzの4ファイル・内容・実行権限・GUIとの版数一致
- SHA256SUMSとFormula構文
- 通常実行のみ：GitHub標準ブランチの現在のソースとローカルソースのGit blob SHA-1照合、既存タグとReleaseの重複検査

macOS側でUnicodeが分解形（NFD）、GitHub側で合成形（NFC）となる日本語ファイル名は、正規化して**同じ名前**として照合します。内容の不一致や正規化後の名前の重複は引き続き拒否します。macOS由来の正規のAppleDoubleメタデータはCUIアーカイブで許容しますが、本体ファイルの欠落・改変は認めません。

## 失敗した場合

使用した `Local_Stage3_日時/` フォルダの `release_stage4_日時.log` を確認してください。`--dry-run` の成功は配布物の検証成功のみを意味し、GitHubへのソース照合や下書き作成の成功を意味しません。

下書き作成の安全条件に失敗した場合は停止し、既存Release・タグを編集しません。GitHubにソースを反映した後は、第3段階を再ビルドせず**第4段階だけ**を再実行できます。作成済みの下書きが存在する場合は、同じタグで再作成・上書きせず停止します。

アプリはアドホック署名であり、Developer ID署名・Apple公証は行っていません。

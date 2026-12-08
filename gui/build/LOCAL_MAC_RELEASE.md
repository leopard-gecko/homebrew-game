# Rogue for macOS：手元のMacからRelease下書きを作成（第3段階）

GUIを生成したMacで、リポジトリのルートにある **`Prepare_Rogue_for_macOS_Release.command`** をダブルクリックします。
すでに完成したGUI/CUI配布ファイルを再利用します。GitHubのmacOSランナー、セルフホストランナー、ゲームの再コンパイルは使いません。

## 初回に必要なもの

- 第2段階の `Build_Rogue_for_macOS.command` が正常終了し、`Rogue.app` が生成・起動できていること。
- Xcode Command Line Tools、Python 3、git、Ruby、macOSの署名・ZIPツールが利用できること。
- GitHub CLI（`brew install gh`）を導入し、`gh auth login` で認証済みであること。Release下書き作成にはGitHubリポジトリへの書き込み権限が必要です。
- ネットワーク接続。GitHub Actionsの成功記録とタグ・Releaseの状態を照合します。

## 実行

1. Finderで `Prepare_Rogue_for_macOS_Release.command` をダブルクリックします。
2. 最新の**完成済み**の `~/Downloads/Rogue_for_macOS_Builds/Run_実行番号/` を自動選択します。途中で失敗した作業フォルダは選択しません。
3. GitHubの成功した軽量ビルドとローカルの実行番号、ソースコミット、アーカイブのSHA-256、Rogue.appの署名を再確認します。
4. `release-ready/` にRelease用のファイルとHomebrew Formulaを準備し、GitHubの **`Rogue for macOS 0.67`（`v0.67`）** の**下書き**を作成します。バージョン番号は `gui/Info.plist` から取得します。
5. [GitHub Releases](https://github.com/leopard-gecko/homebrew-game/releases) で下書きの中身を確認し、問題がなければ **Publish release** で手動公開します。
6. **公開後**に、`release-ready/rogue-mac.rb` をリポジトリルートの同名Formulaに反映します。各ゲーム個別のFormulaは対象外です。

生成されるファイル：

| ファイル | 用途 |
| --- | --- |
| `Rogue_for_macOS_Universal.zip` | Rogue.appの配布用ZIP（追加のZIP包装なし） |
| `rogue-mac-0.67.tar.gz` | Homebrew互換CUI版（数字は自動設定） |
| `SHA256SUMS` | GUI・CUI両方のチェックサム |
| `rogue-mac.rb` | Release公開後に反映するFormula更新候補 |
| `RELEASE_NOTES.md` | 下書きのリリース説明文 |
| `release_metadata.json` | バージョン・対象コミット・ハッシュ情報 |

GitHub Releaseの添付ファイルはGUI ZIP、CUI tar.gz、SHA256SUMS、rogue-mac.rbの4点です。ノートはRelease本文に設定します。

## ターミナルから（任意）

```bash
# GitHubへ書き込まず、検証とRelease用ファイル生成だけを行う
bash Prepare_Rogue_for_macOS_Release.command --dry-run

# 完成済みの最新ローカルビルドから下書きを作成
bash Prepare_Rogue_for_macOS_Release.command

# 特定の実行回から生成した完成品を使用
bash Prepare_Rogue_for_macOS_Release.command 47936294548
```

`Run_実行番号` のフォルダが複数あるとき、引数なしでは完成済みのうちGUI ZIPの更新日時が最も新しいものを使います。実行番号を指定した場合、その番号に一致する完成済みのフォルダのみを選びます。

準備物は各ビルドの `release-ready/` に保存されます。すでに同名のフォルダがある場合は `release-ready_2/`、`release-ready_3/` として作成します。`release.log` に詳細を記録します。

## 誤公開・誤更新を防ぐ仕組み

- Releaseのタグは `v0.67` など、GUI/CUIで共通の `gui/Info.plist` の版数から生成します。
- GitHub Actionsの**軽量ワークフローが成功した正確なコミット**から生成されたローカル完成品のみ使用します。
- ソースコミット、9ゲームの固定コミット、CPU別の検証情報、GUI/CUIの完成品、SHA-256を比較します。
- macOSの `codesign` による署名検査、ZIP再展開後の署名検査、バージョン一致検査を行います。
- 作成するReleaseは **`--draft`** 指定の非公開下書きです。**Publish releaseは自動で実行しません。**
- 公開済みReleaseや別コミットのタグ・下書きは変更しません。同じコミットに属する既存の下書きは再実行で添付ファイルが置き換わる可能性があります。
- FormulaはGitHubのリポジトリへ自動コミット・プッシュしません。公開前にFormulaだけを更新すると、まだ公開されていないURLをHomebrewが参照するので、**必ずRelease公開後**に反映してください。

この方式はアドホック署名のままです。Developer ID署名・Apple公証は実行しません。GitHub Releaseの下書きに置かれても、一般向け配布でGatekeeperの制限がなくなるわけではありません。

GUIだけを再生成する必要がある場合は第2段階の `Build_Rogue_for_macOS.command` を実行し直してください。Releaseの内容を確認するだけなら `--dry-run` を使用します。

### macOSとLinuxでのSHA-256検査

下書き作成スクリプトのチェックサム検査は、macOS標準の `shasum -a 256 -c` を使用します。
GNU/Linux専用の `sha256sum` のインストールは不要です。

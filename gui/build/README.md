# Rogue for macOS — ビルド用スクリプト

このディレクトリには、ローカルMacでのゲームビルド、Universal Binary結合、GUI・CUI配布物作成、Release下書き準備の内部処理を置いています。**通常の操作方法は [LOCAL_BUILD_README.md](../../LOCAL_BUILD_README.md) を参照してください。**

## 主なファイル

| ファイル | 用途 |
| --- | --- |
| `sources.json` / `binaries.txt` | 固定ソースコミットと実行ファイル11本の定義 |
| `refresh-pinned-releases.py` | 公開済み最新Releaseを自動取得し、固定SHA・LICENSE・固定コミット文書を同期 |
| `commit-refreshed-sources.sh` | ビルド成功時だけ、更新された固定コミットと同梱LICENSEを対象限定で自動コミット |
| `build-local-native.sh` / `build-rogues.sh` | arm64・x86_64向けゲームビルド |
| `verify-local-stage1.py` | CPU別アーカイブと固定ソースの検証 |
| `merge-universal.sh` / `verify-universal-input.sh` | Universal Binary結合と検証 |
| `package-local-release.sh` / `package-app.sh` | GUIアプリ・配布ZIP作成、アドホック署名 |
| `package-cui.sh` / `verify-version-pair.sh` | CUI tar.gz作成とGUI/CUI版数確認 |
| `verify-app.sh` / `verify-package-docs.py` | アプリ構造・署名・配布文書の検証 |
| `prepare-release.py` | 配布物からRelease用ファイルとFormula案を生成 |
| `verify-local-remote-source.py` / `create-local-release-draft.sh` | GitHubのRelease用主要ソース照合と非公開下書き作成 |

## 処理上の仕様

- Apple Silicon Macでarm64ネイティブの開発ツールを使い、`-arch arm64` / `-arch x86_64` で両CPU向けにコンパイルしたうえで `lipo` でUniversal Binaryに結合します。Intel向けの開発ツールをRosettaで起動しないため、Rosettaはビルド時に必須ではありません。固定ソースのキャッシュは `~/Library/Caches/Rogue-for-macOS/Sources/` に置きます。
- `gui/Info.plist` の `CFBundleShortVersionString` がGUI・CUI共通の版数の指定元です。
- GUI ZIPにはアプリ、HTML案内書、ライセンスを同梱します。署名・アーカイブ・チェックサム・版数を検証します。ただしDeveloper ID署名・Apple公証は行いません。
- 統合ビルド中のStage1/Stage2中間成果物は一時フォルダで作り、成功後は削除します。ダウンロードフォルダには `Rogue_for_macOS_<版数>/` のGUI ZIP・CUI tar.gz・SHA256SUMS・build.logだけを保存します。失敗時は `Failed_Build_日時/` に作業データを残し、Release準備は新版・旧Stage3形式の両方を扱えます。
- GitHubとの照合はGUI/CUIおよびHomebrewのReleaseに必要な主要ソースを対象とします。既存タグ・Releaseは上書きせず、下書きは自動公開しません。Formulaは更新候補のみ生成します。

ルートの起動ファイルは `Build_Rogue_for_macOS.command` と `Prepare_Rogue_for_macOS_Release.command` の2つです。内部スクリプトを直接実行する必要は通常ありません。

## バージョン指定とGitHub同期

- `version-plist.py`：`Info.plist` の版数を読み取り、XMLの他の部分を変えずに書き換える。`--verify-version-only-from-stdin` で版数以外の差分を拒否する。
- `commit-version.sh`：ビルド前に版数以外の差分やステージ済み変更がないか確認し、ビルド成功後だけ `git commit --only -- gui/Info.plist` する。Git管理外のZIP展開版ではスキップする。
- `refresh-pinned-releases.py`：毎回10種類の最新公開Releaseタグを取得し、タグが指すコミットを `sources.json` に固定する。対応するLICENSE原文と一覧を更新するが、複数版をまとめた案内書は上書きしない。通信や文書取得に失敗した場合は古いソースでビルドを継続せず停止する。ビルド失敗時には作業フォルダの更新記録で元に戻す。
- `commit-refreshed-sources.sh`：更新結果に記録された許可済みパスだけを、ビルド成功後 `git commit --only` する。ほかのステージ済み変更は含めない。
- `sync-release-git.sh`：Release準備時に対象GitHubリポジトリ・標準ブランチ・Gitの未コミット変更・既存タグを検証し、未送信コミットを一覧表示する。明示確認を得た場合のみ通常の `git push` を実行する。`--yes` ではpushしない。

通常ビルドは必ず最新公開Releaseを採用する。`--update-games`、`--keep-games`、通常ビルドの`--offline`は廃止した。`--check-only`、`--dry-run` はローカルソースやGitHubへ書き込まない。Releaseとタグの上書き、強制pushは行わない。FormulaはRelease公開後のActionsで更新する。操作の順序はルートの `LOCAL_BUILD_README.md` を参照。

Homebrew GUI版のReleaseソースは `package-homebrew-gui.py` が、既存のGUI ZIPとソースを照合して生成します。`prepare-release.py` はこのアーカイブのSHA-256と `rogue-gui.rb` を一括生成し、`create-local-release-draft.sh` が下書きに添付します。公開後はGitHub Actionsが `update-formulas-after-publish.py` を使って、ランチャーのFormula 2本だけを更新します。

Release準備ではStage 2のSHA256SUMSを照合し、GUI ZIP・CUI tar.gzの内容は `prepare-release.py` とHomebrew用ソース生成処理が確認します。ログ本文・ビルドフォルダ名の形式や同一工程での再検証は要求しません。

# Rogue for macOS — ビルド用スクリプト

このディレクトリには、ローカルMacでのゲームビルド、Universal Binary結合、GUI・CUI配布物作成、Release下書き準備の内部処理を置いています。**通常の操作方法は [LOCAL_BUILD_README.md](../../LOCAL_BUILD_README.md) を参照してください。**

## 主なファイル

| ファイル | 用途 |
| --- | --- |
| `sources.json` / `binaries.txt` | 固定ソースコミットと実行ファイル10本の定義 |
| `build-local-native.sh` / `build-rogues.sh` | arm64・x86_64向けゲームビルド |
| `verify-local-stage1.py` | CPU別アーカイブと固定ソースの検証 |
| `merge-universal.sh` / `verify-universal-input.sh` | Universal Binary結合と検証 |
| `package-local-release.sh` / `package-app.sh` | GUIアプリ・配布ZIP作成、アドホック署名 |
| `package-cui.sh` / `verify-version-pair.sh` | CUI tar.gz作成とGUI/CUI版数確認 |
| `verify-app.sh` / `verify-package-docs.py` | アプリ構造・署名・配布文書の検証 |
| `verify-local-stage3-release.py` / `prepare-release.py` | 完成配布物の検証とRelease用ファイル生成 |
| `verify-local-remote-source.py` / `create-local-release-draft.sh` | GitHubの主要4ソース照合と非公開下書き作成 |

## 処理上の仕様

- Apple Silicon Macでarm64ネイティブの開発ツールを使い、`-arch arm64` / `-arch x86_64` で両CPU向けにコンパイルしたうえで `lipo` でUniversal Binaryに結合します。Intel向けの開発ツールをRosettaで起動しないため、Rosettaはビルド時に必須ではありません。固定ソースのキャッシュは `~/Library/Caches/Rogue-for-macOS/Sources/` に置きます。
- `gui/Info.plist` の `CFBundleShortVersionString` がGUI・CUI共通の版数の指定元です。
- GUI ZIPにはアプリ、HTML案内書、ライセンスを同梱します。署名・アーカイブ・チェックサム・版数を検証します。ただしDeveloper ID署名・Apple公証は行いません。
- GitHubとの照合対象は版数、固定コミット、GUI本体、CUI本体の4ファイルです。既存タグ・Releaseは上書きせず、下書きは自動公開しません。Formulaは更新候補のみ生成します。

ルートの起動ファイルは `Build_Rogue_for_macOS.command` と `Prepare_Rogue_for_macOS_Release.command` の2つです。内部スクリプトを直接実行する必要は通常ありません。

# Rogue for macOS — GUI・CUI統合ビルド（第1〜第3段階）

このディレクトリと `.github/workflows/build-gui-universal.yml` では、9種類のRogueをmacOSの2種類のCPU向けにコンパイルして**10本のUniversal Binary**に結合し、さらにGUI版AppleScriptアプリを自動生成します。

**GUIの `.app` とCUIのtar.gzを同時に生成し、必要なら同じGitHub Releaseの下書きまで準備します。** 手動での公開操作、CUIのゲーム実行方式、既存のHomebrew Formula、アドホック署名方式は変更しません。

## アプリのバージョン指定（1か所のみ）

アプリの表示バージョンは **`gui/Info.plist` の `CFBundleShortVersionString` だけ**で指定します。
現在の指定は次のとおりです。GUIだけでなく、CUIの配布版数もこれを参照します。

```xml
<key>CFBundleShortVersionString</key>
<string>0.67</string>
```

今後 `0.68` に更新するときは、この `0.67` を `0.68` に変更してGitHub Actionsを新規実行してください。
`package-app.sh` は `gui/docs/` に保存した2本のHTMLとライセンス通知文書を、署名済みのRogue.appと同じ階層にまとめてGUI ZIPへ追加します。アプリバンドル内には追加しないため、書類の更新でアプリの署名が無効になることはありません。`verify-package-docs.py` でソースと同一内容の5文書が含まれることを検査します。

`package-app.sh` が完成アプリの `CFBundleShortVersionString` と `CFBundleVersion` を自動設定します。
0.xx 形式では `0.67` → ビルド番号 `67`、`0.68` → `68` となります。
アプリを生成する `package-gui` ジョブは macOS 26 を使用し、デザインを維持します。
Rogue本体のビルド方法・実行ファイル名・アドホック署名には変更はありません。

## GitHubでの実行方法

1. この一式を `leopard-gecko/homebrew-game` に、ディレクトリ構成を維持して登録します。
2. GitHub の **Actions** → **Build Rogue for macOS (GUI and CUI)** → **Run workflow** を選択します。
3. `preflight` ジョブが必要なビルドスクリプト・素材を確認します。ファイルが不足していればここで停止します。
4. `build-native` の `arm64` と `x86_64` の両ジョブが成功すると `merge-universal` が10本を統合します。
5. `package-gui` が `osacompile` でGUIアプリを生成し、10本のUniversal Binaryと素材を組み込みます。
6. 成功した実行結果の **Artifacts** に、GUIの `Rogue_for_macOS_Universal.zip` とCUIの `rogue-mac-0.67.tar.gz` が作成されます。GUIはZIPの二重包装なしです。
7. **Prepare a draft Release** をオンにしていた場合、`prepare-release` ジョブが両Artifactsを照合して、**非公開のGitHub Release下書き**を作ります。公開はGitHubの **Publish release** で手動操作します。

利用するmacOSランナーは `macos-15`（Apple Silicon）と `macos-15-intel`（Intel）です。ジョブは相互に独立し、両方が成功しなければUniversal版を生成しません。

## 収録する10本

| ファイル | 対象 | ビルド条件 |
| --- | --- | --- |
| `rogue` | Rogue 5.4.5 JEC 通常版 | `make PROGRAM=rogue SAVEFILE=rogue.save SCOREFILE=rogue.scr` |
| `rogue54` | Rogue 5.4.5 JEC ウィザード版 | `make wizard PROGRAM=rogue54 SAVEFILE=rogue.save SCOREFILE=rogue.scr` |
| `rogue-c3` | Rogue Clone III JEC | `make PROGRAM=rogue-c3` |
| `rogue-dos` | Rogue DOS Tribute | `make PROGRAM=rogue-dos` |
| `rogue52` | Rogue 5.2 JEC | `make wizard PROG=rogue52` |
| `rogue36` | Rogue 3.6 JEC | `make PROG=rogue36` |
| `rogue34` | Rogue 3.4 JEC | `make -C src PROGRAM=rogue34` |
| `rogue-c2` | Rogue Clone II JEC | `make PROG=rogue-c2` |
| `roguec2j` | ローグ・クローン２ 日本語版1.3 | `make PROGRAM=roguec2j` |
| `roguehe` | Rogue Hybrid Edition | `make PROG=roguehe` |

5.4の `make wizard` は内部で `make clean` を実行するため、通常版をコピーしてからウィザード版をビルドします。両方の5.4の保存・スコアファイル名は `rogue.save` / `rogue.scr` に統一します。`nm` により通常版に `passwd` が存在せず、ウィザード版に存在することも検査します。

## ファイルの役割

- `preflight.sh`: 旧ビルドファイルの消失などをビルド前に検出し、PythonでマニフェストとInfo.plistを検査。
- `sources.json`: 各Rogueリポジトリと、ビルドに用いる**固定コミットSHA**。毎回`main`の最新版を暗黙に使う方式ではありません。
- `binaries.txt`: 最終成果物に含める10本の名前。
- `build-rogues.sh`: 現在のmacOS CPUに対応する10本をビルドし、`file`・`lipo`・`otool` で検査。
- `merge-universal.sh`: 2つのアーキテクチャのバイナリを1本ずつ`lipo -create`で結合し、再検査。
- `verify-universal-input.sh`: 10本のUniversal Binaryとチェックサムを再検査。
- `package-app.sh`: `osacompile`でアプリを生成し、実行ファイルと画像・アイコン・Info.plistを組み込む。その後、10本→アプリ全体の順にアドホック署名してから`ditto`でZIPにする。
- `verify-app.sh`: アプリバンドル構造・`applet`と10本のCPU構成・署名後の全ゲームのチェックサム、および`codesign --verify --deep --strict`でアプリ署名を検証。
- `package-cui.sh` と `verify-version-pair.sh`: CUI配布物の生成およびGUIとのバージョン一致を検証。
- `prepare-release.py`: 成功済みGUI・CUI配布物を再検証し、SHA-256・下書き本文・Homebrew Formula更新候補を生成。
- `create-release-draft.sh`: 既存タグ・下書き状態・コミットを検査し、公開しないGitHub Release下書きを準備。

Universal版のtar.gzには、10本の実行ファイルと `source-commits.tsv`、`SHA256SUMS`、`README.txt` が入ります。

## 検証と注意点

- 各ファイルがMach-Oであり、指定したCPU用にコンパイルされていること。
- 結合後の10本すべてに `arm64` と `x86_64` が含まれること。
- 2つのCPU用ビルドで**同じコミット**が使われたこと。
- `otool -L` の結果がmacOS標準の `/usr/lib` または `/System/Library` 以下の動的ライブラリだけを参照すること。新たに組込みライブラリが必要になった場合は、この検査を安易に解除せず、次段階のアプリパッケージ化と整合させます。

**ビルド成功は、Intel・Apple Silicon双方でのゲーム実機動作を保証しません。** Terminal操作、日本語表示、セーブデータの互換性、GUIとCUIでの設定共有、最小サポートmacOSバージョンは別途実機検証します。

## 既存ランチャーとの関係

今回のGUIアプリでは、5.4の実行ファイル切替を次のように変更しました。

- 通常モード：`rogue`
- 隠しウィザードモード：`rogue54`

CUI版はこれまでどおりHomebrewの`rogue54`を使用し、変更していません。GUI版はアプリ起動中の隠しモード切替でも実行ファイルを再選択し、ゲームのセーブ名は両方 `rogue.save` に統一しています。

## GUIアプリの配置と検証

`Rogue.app/Contents/MacOS/bin/` に10本のUniversal Binary、`Contents/Resources/` に2枚のPNGと `Assets.car` を配置します。ゲーム起動時の実行ファイルパスと「アプリに戻る」時のバンドルパスはAppleScript内で別管理します。`Info.plist` は `osacompile` が生成した内容を土台に、ユーザー提供のアプリ識別子などを反映します。

`Contents/Resources/BuildInfo` に各Rogueの固定コミット、署名前のチェックサム（`SHA256SUMS.before-signing`）および署名後のチェックサム（`SHA256SUMS`）を格納します。アプリのZIP化と展開後の検査を両方行います。

**制限**: ビルドは**アドホック署名済みですが、Developer ID未署名・未公証**です。マウス操作・Terminal制御・保存再開・アイコンの視覚的反映・対応する最古のmacOSは、両CPUでの実機検証が必要です。

ビルドが失敗した場合は、Actionsの失敗したジョブを開き、該当Rogueのコンパイルログまたは動的ライブラリ検査の結果を確認してください。ソースのコミットを更新する場合は、`sources.json` にGitHub上で確認した40文字のSHAを記載してください。

## 2026-12-07 復旧について

前回の第3・第4段階の差分ZIPをアップロードした際、`gui/build/` が差分ファイルだけに置き換わり、
成功済みの第1・第2段階の4ファイルが消えてしまいました。
本配布セットは第1〜第4段階の全ファイルとGUI素材（PNG/WebP、`Assets.car`、`Info.plist`）を含む**完全版**です。
すべてのフォルダを展開した状態で同名ファイルを上書きしてください。
既存のCUIランチャー、各Rogue用Homebrew Formula、他のリポジトリは変更しません。

## macOSの「壊れているため開けません」への対策

初期の自動生成版では、`osacompile` の署名がある状態でゲーム・画像・`Info.plist` を後から変更したため、署名が無効になっていました。アプリの全ファイルを配置した後に再署名し、`codesign --verify --deep --strict --verbose=2` で検査する処理を追加しました。ZIPを展開した後のアプリに対しても同じ検査を実行します。

なお、アドホック署名は **Gatekeeperの一般配布審査を通す署名ではありません**。自分が生成した信頼できるテスト版を開く場合、Finderからのダウンロードによって付いた隔離属性（quarantine）を取り除く必要があることがあります。

```bash
# 例: ダウンロードしたZIPを展開した Rogue.app を、信頼できると確認した場合だけ
APP="$HOME/Downloads/Rogue.app"
codesign --verify --deep --strict --verbose=2 "$APP"
xattr -dr com.apple.quarantine "$APP"
open "$APP"
```

**一般向け配布**には、この後の段階でDeveloper IDによる署名とAppleの公証を導入してください。アドホック署名済みでも、開発版に付いた隔離属性を配布者側から解除することはできません。自分の生成物であることを確認せず、未知のアプリに隔離属性解除を実行しないでください。

## 統合版の追加事項（0.67）

- 正式名称は **Rogue for macOS** で統一します。
- 唯一のバージョン指定は `gui/Info.plist`。`package-cui.sh` はCUIの `VERSION` を自動的に埋め込みます。
- `preflight` → `build-native`（arm64/x86_64）／`build-cui`（Ubuntuで並列）→ `merge-universal` → `package-gui` の順で実行します。
- `build-cui` はCUI 4ファイルをtar.gz化して単独のArtifactにします。`package-gui` はこれを取得し、GUIとCUIのバージョンを照合します。
- 成果物は `Rogue_for_macOS_Universal.zip` と `rogue-mac-0.67.tar.gz` の2種類。後者のファイル名は版数に応じて変更されます。従来のUniversal Binary単体アーカイブも残します。
- 既存のHomebrew Formulaは変更しません。配布用の新FormulaはRelease下書きの添付ファイルとして生成し、**公開後に人が反映**します。
- GUIアプリの配色、AppleScript操作、CRT表示、アドホック署名は現在の成功済み仕様を維持します。

## 第3段階：GitHub Release下書きの自動作成

`workflow_dispatch` に `prepare_release`（画面表示：**Prepare a draft Release**）を追加しました。**初期値はオン**です。オフの場合は従来どおりビルドとArtifacts生成のみを行い、Releaseには触れません。

オンの場合は `package-gui` と `build-cui` の成功後、Ubuntu上の `prepare-release` ジョブが以下を確認します。

- GUI ZIPの正常な展開、アプリ名 `Rogue for macOS`、バージョン、10本のゲーム実行ファイル。
- CUIのtar.gzが従来どおり4ファイルであり、実行スクリプトに同じバージョンが設定されていること。
- 両配布物のSHA-256。`SHA256SUMS` を生成して照合します。
- 元の `rogue-mac.rb` を雛形として、新しいReleaseのダウンロードURL、版数、ハッシュ、バージョンテストを更新したFormulaを作ります。**元のFormulaは上書きしません。**

検査が全て成功すると、`v0.67` など `gui/Info.plist` と一致するタグ名で、**未公開のGitHub Release下書き**を作ります。下書きには以下の4ファイルを添付します。

- `Rogue_for_macOS_Universal.zip` — GUI用。
- `rogue-mac-0.67.tar.gz` — CUI用（バージョン番号に連動）。
- `SHA256SUMS` — 上記2ファイルのハッシュ。
- `rogue-mac.rb` — Homebrew更新用の候補ファイル。

作成準備の出力（Release本文・JSONなどを含む）は **Rogue-for-macOS-Release-Preparation** というArtifactsにも保存します。

### 再実行と公開操作

- **下書きは自動公開されません。** GitHubのReleasesで内容を確認後、**Publish release** を押して公開します。
- 既存の**公開済み**Releaseは変更しません。既存下書きの更新は、同じタグ・同じソースコミットの場合だけ許可します。既存下書きに同名ファイルがあれば置き換えます。
- 以前のタグが別のコミットを指す場合も安全のため停止します。同じ版数を異なるソースで再発行したい場合は、まず `Info.plist` の版数を上げてください。
- GitHub ActionsでのRelease作成には `contents: write` 権限を使います。もし403エラーになったら、リポジトリや組織のActions権限設定をご確認ください。
- **Homebrew Formulaは自動コミットしません。** 公開が完了してダウンロード可能になってから、添付された新しい `rogue-mac.rb` でルートのFormulaを更新してください。
- AppleのDeveloper ID署名や公証は導入しません。GUIの従来の外観を維持するためアプリ生成環境は `macos-26` のままです。

## Release下書き用Artifact名の一致検査（修正）

`actions/upload-artifact@v7` の `archive: false` では、単一ファイルの**ファイル名**が実際のArtifact名になります。
そのためGUI成果物をRelease準備ジョブで取得するときは、必ず `Rogue_for_macOS_Universal.zip` を指定してください。
過去に `Rogue-for-macOS-Universal-App` という表示用の別名で取得しようとして、Release準備のみ失敗したことがあります。
`preflight.sh` はGUIアップロード／Releaseダウンロードの両ステップで同名が使われていることを検査します。

すでに生成されたGUI/CUIのバイナリ自体に問題はなく、今回変更したのはワークフローの取得名と事前検査・説明だけです。
ZIP登録後は**新しいワークフロー実行**で検証してください。以前の失敗した実行をそのまま再実行しても、以前のコミットにある古いワークフローで実行される場合があります。

## 2026-12-08：Release用GUI ZIPのダウンロード修正

GitHub Actions Run #47921918019 では、GUI/CUIのビルドとArtifactアップロード、
両者のバージョン一致確認は成功しました。しかし `prepare-release` で
`Release preparation failed: both GUI ZIP and CUI tar.gz must already exist`
となり停止しました。

原因は `actions/download-artifact@v8` が、`archive: false` で直接アップロードされた
GUI用ZIPを自動展開し、`release-input/gui/Rogue_for_macOS_Universal.zip` を残さなかったことです。
CUI tar.gzは正常にダウンロードされていました。

`Download GUI ZIP from this workflow run` に `skip-decompress: true` を指定し、
GUI用ZIPのままRelease準備処理へ渡すよう修正しました。
また `preflight.sh` でこの指定を必須とし、再発時には最初のLinuxジョブで停止します。
ファイルが見つからない場合のエラーメッセージも改善しました。

修正後は **新しいコミットから新規にワークフローを実行**してください。
成功したArtifactsの作成とRelease下書きの準備は別工程です。
公開操作は引き続き手動で行い、GitHub Releaseは自動公開しません。
GUIのデザイン、AppleScript、ゲームのビルド条件、アドホック署名方式、
Homebrew Formulaには変更を加えていません。

## 軽量ビルド（GUIを手元のMacで作る方式）

追加ワークフロー `.github/workflows/build-for-local-mac.yml` は
macOS 15のarm64・IntelランナーでRogue実行ファイルをそれぞれビルドし、
CUI版はUbuntuで配布用tar.gzを作成します。
最終のUbuntuジョブで9種類のゲームのソースコミット・10本の構成と
GUI/CUI共通バージョンを照合し、ハンドオフ用のチェックサムを作成します。

この軽量ワークフローでは `merge-universal.sh`、`package-app.sh` と
macOS 26の `package-gui` を実行しません。従来の全自動ビルドは変更していません。
軽量成果物の取得方法とMacでの手動動作確認は
[`LOCAL_MAC_HANDOFF.md`](LOCAL_MAC_HANDOFF.md) を参照してください。

## ローカルMacでのワンクリック完成（第2段階）

GitHubの `build-for-local-mac.yml` が生成した4つのArtifactsを、
ルートの `Build_Rogue_for_macOS.command` が自動取得します。
**同じ実行回のソースコミットだけ**をgitで取得し、
`verify-local-handoff.py` → `merge-universal.sh` → `package-app.sh` →
`verify-app.sh` → `verify-version-pair.sh` の順で実行します。
macOS 26のGitHub提供ランナーは使いません。コードと手順は
[`LOCAL_MAC_HANDOFF.md`](LOCAL_MAC_HANDOFF.md) を参照してください。
GUIはmacOS 26での生成を推奨します。GitHub Release下書きの作成はこの段階では自動化しません。

## Mac上でのRelease下書き作成（第3段階）

GitHub側の軽量ビルドが成功し、手元のMacでGUI/CUIの生成・検証が終了したら、
リポジトリルートにある `Prepare_Rogue_for_macOS_Release.command` を実行します。
第2段階の `Build_Rogue_for_macOS.command` を再実行する必要はありません。

- GitHub側の実行結果とMacの完成品に紐づくコミット・SHA-256を照合します。
- `prepare-release.py` で `release-ready/` にGUI ZIP・CUI tar.gz・`SHA256SUMS`・`rogue-mac.rb`・`RELEASE_NOTES.md` を生成します。
- `create-release-draft.sh` を使って **非公開の下書きだけ**を作成し、公開済みReleaseと異なるソースコミットのタグ・下書きは拒否します。
- `--dry-run` はGitHubに書き込まない事前検証です。

詳細は [LOCAL_MAC_RELEASE.md](LOCAL_MAC_RELEASE.md) を参照してください。
GUIの開発・署名方法、各Rogueのソースコミット、CUIの動作、従来のGitHub完結ワークフローは変えていません。

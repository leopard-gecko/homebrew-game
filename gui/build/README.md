# Rogue for macOS — Universal Binary 自動ビルド（第1・第2段階）

このディレクトリと `.github/workflows/build-gui-universal.yml` では、9種類のRogueをmacOSの2種類のCPU向けにコンパイルし、**10本のUniversal Binary**に結合します。

**この段階では GUI の `.app` は作成しません。** AppleScriptの変更、CUIランチャーの変更、Homebrew Formulaの変更、GitHub Releaseへの公開、コード署名・公証も行いません。次段階のアプリ生成に使う実行ファイル一式を作成します。

## GitHubでの実行方法

1. この一式を `leopard-gecko/homebrew-game` に、ディレクトリ構成を維持して登録します。
2. GitHub の **Actions** → **Build Rogue for macOS Universal binaries** → **Run workflow** を選択します。
3. `build-native` の `arm64` と `x86_64` の両ジョブが成功したあと、`merge-universal` が10本を統合します。
4. 成功した実行結果の **Artifacts** にある `Rogue-for-macOS-Universal-Binaries` を取得します。展開すると `Rogue_for_macOS_Universal_Binaries.tar.gz` が入っています。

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

- `sources.json`: 各Rogueリポジトリと、ビルドに用いる**固定コミットSHA**。毎回`main`の最新版を暗黙に使う方式ではありません。
- `binaries.txt`: 最終成果物に含める10本の名前。
- `build-rogues.sh`: 現在のmacOS CPUに対応する10本をビルドし、`file`・`lipo`・`otool` で検査。
- `merge-universal.sh`: 2つのアーキテクチャのバイナリを1本ずつ`lipo -create`で結合し、再検査。

Universal版のtar.gzには、10本の実行ファイルと `source-commits.tsv`、`SHA256SUMS`、`README.txt` が入ります。

## 検証と注意点

- 各ファイルがMach-Oであり、指定したCPU用にコンパイルされていること。
- 結合後の10本すべてに `arm64` と `x86_64` が含まれること。
- 2つのCPU用ビルドで**同じコミット**が使われたこと。
- `otool -L` の結果がmacOS標準の `/usr/lib` または `/System/Library` 以下の動的ライブラリだけを参照すること。新たに組込みライブラリが必要になった場合は、この検査を安易に解除せず、次段階のアプリパッケージ化と整合させます。

**ビルド成功は、Intel・Apple Silicon双方でのゲーム実機動作を保証しません。** Terminal操作、日本語表示、セーブデータの互換性、GUIとCUIでの設定共有、最小サポートmacOSバージョンは別途実機検証します。

## 既存ランチャーとの関係

今回の10本をGUIアプリに組み込む段階で、AppleScriptの5.4の実行ファイル切替を次のように変更する予定です。

- 通常モード：`rogue`
- 隠しウィザードモード：`rogue54`

CUI版はこれまでどおりHomebrewの`rogue54`を使用し、変更しません。現行GUI版も、この段階では変更していません。

ビルドが失敗した場合は、Actionsの失敗したジョブを開き、該当Rogueのコンパイルログまたは動的ライブラリ検査の結果を確認してください。ソースのコミットを更新する場合は、`sources.json` にGitHub上で確認した40文字のSHAを記載してください。

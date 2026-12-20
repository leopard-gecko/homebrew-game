# Rogue for macOS

**Rogue for macOS** は、古典的なダンジョン探索ゲーム「Rogue」のさまざまなバージョンを、Macで手軽に遊ぶためのランチャーです。

画面からゲームを選んで起動できる **GUI版** と、ターミナル上で操作する **CUI版（`rogue-mac`）** を用意しています。ゲームごとの日本語・英語表示やカラー表示などを設定できます。

通常のメニューでは、Rogue 5.4、Clone III、DOS Tribute、5.2、3.6、3.4 の6種類から選べます。 隠しモードではRogue 5.3などの派生版も選べます。

- [**Rogue for macOS 紹介・配布サイト**](https://leopard-gecko.github.io/jrogue/)

## GUI版を使う

### ダウンロードして使う（Homebrew不要）

1. [Rogue for macOS 配布サイト](https://leopard-gecko.github.io/jrogue/)からGUI版をダウンロードします。
2. ZIPを展開し、`Rogue.app` を「アプリケーション」フォルダなどに置きます。
3. `Rogue.app` を開き、遊びたいバージョンを選んで **「冒険をはじめる」** をクリックします。

この配布版にはゲーム本体が含まれており、**Apple Silicon Mac・Intel Macの両方**で使用できます。Homebrewのインストールは必要ありません。

> このアプリはAppleの公証を受けていません。初回起動時にmacOSが開くのを制限した場合は、[Appleの案内](https://support.apple.com/ja-jp/guide/mac-help/mh40616/mac)に従って、ご自身で入手元を確認したうえで開いてください。

### Homebrewでインストールする

[Homebrew](https://brew.sh/)をお使いの方は、次のコマンドでGUI版をインストールできます。

```sh
brew tap leopard-gecko/game
brew trust --tap leopard-gecko/game
brew install rogue-gui
rogue-gui setup
```

`rogue-gui setup` は、Homebrewが管理する `Rogue.app` をFinderから開けるように登録します。通常は `/Applications/Rogue.app`、書き込み権限がない場合は `~/Applications/Rogue.app` に登録します。既存のアプリを上書きすることはありません。

この方式では、ゲーム本体もHomebrewが管理します。ターミナルから `rogue-gui` と入力して起動することもできます。

※ `brew trust --tap` は、このtapに含まれるFormulaなどを信頼する設定です。

## CUI版（ターミナル用）を使う

ターミナルからRogueを選んで遊びたい方には、CUI版の **`rogue-mac`** を用意しています。

```sh
brew tap leopard-gecko/game
brew trust --tap leopard-gecko/game
brew install rogue-mac
rogue-mac
```

起動するとバージョン選択メニューが表示されます。操作方法は [CUI版の案内書（日本語）](README_rogue-mac_ja.md) をご覧ください。 [English guide](README_rogue-mac.md) もあります。

## 遊び方・設定

GUI版では、Rogueのバージョン、表示言語、プレイヤー名、表示方法などを選び、ボタンを押して冒険を始められます。ゲーム本体はターミナルで動作します。

ゲーム中の操作方法は、アプリ内の「運命の洞窟への案内書」や、ゲーム中の `?` コマンドで確認できます。移動などのゲーム操作では、Macの入力モードを英数にしてください。

GUI版とCUI版は設定を共有します。セーブファイルやスコアファイルは、バージョンごとに次の場所へ保存されます。

```text
~/Library/Application Support/Rogue/
```

新しいRogue 5.4 JECは、旧5.4.5 JECのセーブ・スコアと互換性がありません。新ランチャーの初回起動時に、以前の `5.4/` は `5.4.5/` に移動し、新5.4の `5.4/` を用意します。既に両フォルダが存在している場合はデータを上書きせず停止します。GUIの5.4ウィザード版は `rogue-wizard.save`、通常版は `rogue.save`、共通スコアは `rogue.scr` を使用します。

## 更新

- **ダウンロード版GUI**：[Rogue for macOS 配布サイト](https://leopard-gecko.github.io/jrogue/)から最新版をダウンロードし、`Rogue.app` を更新してください。
- **Homebrew版GUI・CUIと各ゲーム**：`brew update`、続けて `brew upgrade` を実行してください。

## 関連文書

- [Rogue for macOS 紹介・配布サイト](https://leopard-gecko.github.io/jrogue/)
- [CUI版の案内書（日本語）](README_rogue-mac_ja.md) / [English guide](README_rogue-mac.md)
- [ライセンス・原典の表記](gui/docs/LICENSE/)

開発・ビルド・Releaseの作成手順は、[開発者向け文書](LOCAL_BUILD_README.md)にまとめています。Homebrew GUI版の実装に関する説明は [こちら](gui/homebrew/README.md) をご覧ください。

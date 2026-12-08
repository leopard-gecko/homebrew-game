# GUI配布用の添付文書

このディレクトリは **Rogue for macOS** のGUI版ZIPに収録する文書を管理します。`gui/build/package-app.sh` は署名済み `Rogue.app` の外側に文書を配置し、`Rogue_for_macOS_Universal.zip` にまとめます。CUI版のtar.gzには収録しません。

## 配布ZIPの構成

```text
Rogue.app/
始めにお読みください.html
運命の洞窟への案内書.html
LICENSE/
  NOTICE.txt
  README.md
  rogue5.4.5/
  rogue5.2/
  rogue3.6/
  rogue3.4/
  rogue-clone-iii/
  rogue-clone-ii/
  rogue-dos-tribute/
  rogue-hybrid-edition/
  ローグ・クローン２ 日本語版１.３/
```

`LICENSE/` 以下には各バージョンのライセンス・原典文書を保管しています。ライセンス文書は元の記載内容を優先して保存し、個々のゲームのライセンスに置き換わる統一ライセンスを作成するものではありません。

同梱の2本のHTMLはオフラインで開けますが、GUIの案内書ボタンは従来どおりWebサイトを開きます。

**公開前の注意：** `NOTICE.txt` や原典由来の文書には、現在の配布番号・機能と異なる歴史的記載が残る場合があります。同梱するすべてのゲームについて、最新の配布元とライセンス・著作権表示の充足状況を別途確認してください。

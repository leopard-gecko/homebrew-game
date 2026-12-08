# GUI配布用の添付文書

このディレクトリの文書は **Rogue for macOS** のGUI配布用です。`gui/build/package-app.sh` が `Rogue.app` とともに `Rogue_for_macOS_Universal.zip` に収録します。CUI用Homebrew tar.gzには含めません。

- `始めにお読みください.html`：GUIの利用案内（添付された文書をそのまま収録）
- `運命の洞窟への案内書.html`：9バージョン対応、白背景の単体HTML。オフラインでも閲覧可能
- `LICENSE/`：添付された `LISENCE.zip` の文書3点を収納。元のテキストを変更していません。`__MACOSX`、リソースフォーク、`.DS_Store` は取り除き、ディレクトリ名の誤字を `LICENSE` に統一しています。

## 配布ZIPの構成

```
Rogue.app/
始めにお読みください.html
運命の洞窟への案内書.html
LICENSE/
  NOTICE.txt
  rogue5.4.5/LICENSE.TXT
  ローグ・クローン２ 日本語版１.３/README.doc.txt
```

既存の「案内書」ボタンは従来どおりWebサイトの案内書を開きます。同梱のHTMLはインターネットがない場合にも手動で閲覧できます。

**注意：** `LICENSE/` には提供された原本文書のみ収録しています。`NOTICE.txt` は現在の全9バージョンを列挙しておらず、`rogue5.4.5/LICENSE.TXT` には旧版の配布番号と現在廃止されているオプションへの記述が残っています。これらは元の文書の保存を優先し、今回の修正では改変していません。公開に先立ち、すべての同梱ゲームに適用されるライセンス・著作権表示を最新版の各ゲームの配布元と照合して充足してください。

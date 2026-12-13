# Homebrew GUI版 — Rogue for macOS Release連動

GUI版のソースアーカイブとFormulaを個別に作成する必要はありません。

1. `Build_Rogue_for_macOS.command` で**未使用の新しいバージョン**を指定し、ビルドします。
2. `Prepare_Rogue_for_macOS_Release.command` を実行します。Release用フォルダに次が自動作成されます。
   - `Rogue_for_macOS_Universal.zip`
   - `rogue-mac-<version>.tar.gz`
   - `rogue-gui-<version>-src.tar.gz`
   - `rogue-mac.rb`、`rogue-gui.rb`
   - `SHA256SUMS`（3つのアーカイブを検証）
3. GitHub上で非公開Release下書きを確認し、**Publish release** を押します。
4. GitHub Actions「Update launcher Homebrew formulae after Release」が、公開済み配布アーカイブのSHA-256を照合して、既定ブランチの `rogue-mac.rb` と `rogue-gui.rb` の配布URL・版数・SHA-256・テスト版数を更新します。

Formula更新はGitHub Actionsの `contents: write` 権限と、既定ブランチへのpush許可が必要です。保護ルールでpushが制限されている場合、自動更新は失敗し、Actionsのログに理由が残ります。`rogue52-wizard.rb` 等のゲームFormulaは更新しません。

**最初の利用前**に、本変更一式（ワークフロー、`rogue-gui.rb`、GUIビルドスクリプト、Release準備スクリプト）をGitHubの既定ブランチへコミットしてください。既存タグ・Releaseは書き換えません。最新版GUIソースが更新された場合は新しいアプリ版数でリリースしてください。同じ版数でソースアーカイブだけ差し替えることはしません。

Homebrew版の利用者は公開・Formula更新後に `brew install leopard-gecko/game/rogue-gui` と `rogue-gui setup` を実行します。完成済みUniversal版の配布とHomebrewのゲーム本体管理は引き続き独立しています。

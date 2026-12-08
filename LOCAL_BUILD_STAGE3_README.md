# Rogue for macOS — 完全ローカルビルド 第3段階

第2段階の動作確認済みソースをもとに、**arm64 / x86_64用のRogueビルドと、Universal化・GUI/CUI配布物作成を1回のダブルクリックで連続実行**します。

## 実行方法

完全版ZIPを展開したフォルダで、`Build_Rogue_for_macOS_Local.command` をダブルクリックします。

Terminalでの実行方法:

```bash
# 事前検査のみ。ゲームのコンパイルやGUI/CUIパッケージングは行わない
bash Build_Rogue_for_macOS_Local.command --check-only

# 取得済みソースキャッシュだけでビルド（ネットワーク不要）
bash Build_Rogue_for_macOS_Local.command --offline

# 全工程を通して実行（キャッシュにない固定ソースだけ初回取得）
bash Build_Rogue_for_macOS_Local.command
```

初回はソースの取得にGitHubへの通信が必要になる場合があります。**GitHub Actionsは一切使用しません。** `--offline` ではGitHubへのソース取得も行いません。

### 出力先

```text
~/Downloads/Rogue_for_macOS_Builds/
└── Local_Stage3_YYYYMMDD_HHMMSS/
    ├── build.log                         （第1・第2段階を含む統合ログ）
    ├── stage1/
    │   ├── rogue-native-arm64.tar.gz
    │   ├── rogue-native-x86_64.tar.gz
    │   ├── SHA256SUMS
    │   └── build.log
    └── stage2/
        ├── dist/
        │   ├── Rogue.app
        │   ├── Rogue_for_macOS_Universal.zip
        │   ├── rogue-mac-0.67.tar.gz       （実際の版数に連動）
        │   └── SHA256SUMS
        ├── universal/                     （Universal化した10実行ファイル）
        ├── archives/                      （Universalバイナリのtar.gz）
        └── build.log
```

最終的に配布するファイルは `stage2/dist/Rogue_for_macOS_Universal.zip` と `stage2/dist/rogue-mac-0.67.tar.gz` です。添付文書や `LICENSE/` はGUI版ZIP内に収録されます。

## これまでの第1段階・第2段階との互換性

- `Build_Rogue_for_macOS_Local_Stage1.command` と `Build_Rogue_for_macOS_Local_Stage2.command` は、**引数なしでの従来の動作を維持**します。
- 両スクリプトに `--output-dir DIR` を追加し、第3段階から成果物の場所を明示できるようにしました。指定先は存在しない絶対パスで、親ディレクトリが存在する必要があります。既存の成果物は上書きしません。
- 第3段階は第1段階が今回生成したディレクトリを第2段階に明示的に渡すので、別の日の成果物を誤用しません。
- 子スクリプトの終了時のReturnキー待ちは抑止し、**最後に1回だけ**終了操作を受け付けます。
- 成功・失敗のログはそれぞれの段階と統合ログに残し、失敗時には次の段階に進みません。

## 変更範囲と注意

この段階で変更・追加するファイルは以下の4点だけです。

- `Build_Rogue_for_macOS_Local.command`（新規）
- `Build_Rogue_for_macOS_Local_Stage1.command`（`--output-dir` の追加）
- `Build_Rogue_for_macOS_Local_Stage2.command`（`--output-dir` の追加）
- `LOCAL_BUILD_STAGE3_README.md`（新規）

GUI・CUIのランチャー本体、Rogueのゲームソース、案内書、ライセンス、GitHub Actions、署名・検証処理は変更していません。

本スクリプトはmacOS専用です。作成環境はLinuxのため、構文・連携・異常系の検査は行いますが、**Mac実機での最終動作確認は必要**です。アプリへの署名は従来どおりアドホック署名であり、Developer ID署名・Appleの公証は行いません。GitHubへのRelease作成・公開は、次の段階で扱います。

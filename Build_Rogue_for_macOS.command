#!/bin/bash
# Rogue for macOS: one-click local build and packaging.
# Build 10 games in two CPU slices, then package and verify GUI + CUI.
# This script does not use GitHub Actions or publish GitHub Releases.
set -euo pipefail
umask 077

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
stage1_script="$repo_root/gui/build/build-local-native.sh"
stage2_script="$repo_root/gui/build/package-local-release.sh"
version_script="$repo_root/gui/build/version-plist.py"
commit_script="$repo_root/gui/build/commit-version.sh"
base="$HOME/Downloads/Rogue_for_macOS_Builds"
work=''
offline=0
check_only=0
requested_version=
version_flag=0
packages_verified=0

show_help() {
  cat <<'HELP'
Rogue for macOS — 完全ローカルビルド

ダブルクリックすると、Mac上で以下を連続実行します。
  (1) arm64とx86_64のRogue各10本を固定ソースからビルド
  (2) Universal Binaryに結合、GUI ZIP・CUI tar.gzを作成して検証

オプション:
  --check-only   macOSのツールチェーンと必要なローカルファイルを事前検査
  --offline      取得済みのGitソースキャッシュだけでビルドする
  --set-version VERSION  バージョンを指定してビルド（例: 0.69）
                 ダブルクリック時は入力欄が表示され、Returnで現行版数を維持
                 ビルド成功後、Info.plistの版数変更だけを自動コミット
  --help         この説明を表示

出力: ~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/
配布物: 上記フォルダのstage2/dist/
ソースキャッシュ: ~/Library/Caches/Rogue-for-macOS/Sources/
GitHub Actions・Releaseの作成や公開、GitHubへのpushは行いません。
HELP
}

finish() {
  local status=$?
  trap - EXIT
  printf '\n'
  if [[ "$status" -eq 0 ]]; then
    if [[ "$check_only" -eq 1 ]]; then
      echo 'ローカルビルドの事前検査が完了しました。'
    else
      echo 'GUI版・CUI版のローカルビルドが完了しました。'
    fi
  else
    if [[ "$packages_verified" -eq 1 ]]; then
      echo 'GUI/CUI配布物は作成済みですが、Gitの版数コミット処理が失敗しました。' >&2
      echo '配布物は保持されています。Gitのメッセージを確認してください。' >&2
    fi
    printf 'ローカルビルドでエラーが発生しました（終了コード %s）。\n' "$status" >&2
    if [[ -n "$work" ]]; then
      printf '統合ログ: %s/build.log\n' "$work" >&2
      printf '第1段階ログ: %s/stage1/build.log\n' "$work" >&2
      printf '第2段階ログ: %s/stage2/build.log\n' "$work" >&2
    fi
    echo '途中の成果物は公開・アップロードされません。' >&2
  fi
  # Child scripts have stdin closed so they cannot interrupt the pipeline
  # with their own interactive Return prompts; only this wrapper prompts.
  if [[ -t 0 ]]; then
    printf 'Returnキーで終了します: '
    read -r _answer || true
  fi
  exit "$status"
}
trap finish EXIT

while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --check-only) check_only=1; shift ;;
    --offline) offline=1; shift ;;
    --set-version)
      [[ "$#" -ge 2 && "$version_flag" -eq 0 && -n "$2" ]] || {
        echo "--set-versionには版数を1つ指定してください。" >&2; exit 2;
      }
      version_flag=1; requested_version="$2"; shift 2 ;;
    --help|-h) trap - EXIT; show_help; exit 0 ;;
    *) printf '不明な引数: %s\n' "$1" >&2; show_help >&2; exit 2 ;;
  esac
done

[[ "$check_only" -eq 0 || "$version_flag" -eq 0 ]] || {
  echo "--check-onlyと--set-versionは同時に指定できません。" >&2; exit 2;
}

[[ "$(uname -s)" == Darwin ]] || { echo 'このビルドはmacOS専用です。' >&2; exit 2; }
# Use only Apple-provided tools so a Homebrew shell environment cannot
# silently change compiler architecture or link against third-party runtimes.
export PATH='/usr/bin:/bin:/usr/sbin:/sbin'
for script in "$stage1_script" "$stage2_script" "$commit_script"; do
  [[ -s "$script" ]] || { echo "必要なスクリプトがありません: $script" >&2; exit 2; }
  /bin/bash -n "$script"
done
for file in "$repo_root/gui/build/sources.json" \
  "$repo_root/gui/build/binaries.txt" \
  "$repo_root/gui/build/merge-universal.sh" \
  "$repo_root/gui/build/package-app.sh" \
  "$repo_root/gui/build/package-cui.sh" \
  "$repo_root/gui/build/verify-local-stage1.py" \
  "$version_script" \
  "$repo_root/gui/build/verify-package-docs.py" \
  "$repo_root/gui/Info.plist" \
  "$repo_root/gui/Rogue_for_macOS.applescript" \
  "$repo_root/gui/docs/始めにお読みください.html" \
  "$repo_root/gui/docs/運命の洞窟への案内書.html" \
  "$repo_root/gui/docs/LICENSE/NOTICE.txt"; do
  [[ -s "$file" ]] || { echo "必要なファイルがありません: $file" >&2; exit 2; }
done
for command in python3 git make cc lipo otool osacompile codesign ditto plutil shasum tar arch; do
  command -v "$command" >/dev/null || { echo "必要なmacOSコマンドがありません: $command" >&2; exit 2; }
done

# --check-only is strictly read-only; interactive version input is for real builds.
current_version="$(python3 "$version_script" --get)"
if [[ "$check_only" -eq 0 ]]; then
  # Do not let a build auto-commit an unrelated Info.plist edit.
  /bin/bash "$commit_script" --preflight
  if [[ "$version_flag" -eq 0 && -t 0 ]]; then
    printf '\n現在のアプリバージョン: %s\n' "$current_version"
    printf '新しいバージョン（Returnで変更なし）: '
    IFS= read -r requested_version || true
  fi
  if [[ -n "$requested_version" ]]; then
    python3 "$version_script" --set "$requested_version"
  fi
  current_version="$(python3 "$version_script" --get)"
fi

mkdir -p "$base"
chmod 700 "$base"
stamp="$(date +%Y%m%d_%H%M%S)"
work="$base/Local_Stage3_${stamp}"
index=2
while [[ -e "$work" ]]; do
  work="${base}/Local_Stage3_${stamp}_${index}"
  index=$((index + 1))
done
mkdir -m 700 "$work"
exec > >(tee -a "$work/build.log") 2>&1
printf '=== Rogue for macOS / 完全ローカルビルド・第3段階 ===\n'
printf '作業フォルダ: %s\n' "$work"
printf 'ソースフォルダ: %s\n' "$repo_root"
printf 'バージョン: %s\n' "$current_version"
if [[ "$offline" -eq 1 ]]; then
  echo 'モード: オフライン（固定ソースが全てキャッシュ済みであること）'
else
  echo 'モード: 通常（不足する固定ソースのみGitHubから取得）'
fi

# Stage 1 and 2 each create their requested output folder themselves, never
# overwriting earlier runs. Explicitly hand this run's Stage 1 result to Stage 2.
# This avoids accidentally choosing a stale or incomplete Stage 1 build.
if [[ "$check_only" -eq 1 ]]; then
  printf '\n[事前検査] Apple開発ツールによる両CPU向けコンパイルを検査\n'
  /bin/bash "$stage1_script" --check-only --output-dir "$work/stage1" </dev/null
  printf '\n[事前検査] GUI/CUIパッケージ用コマンドを確認\n'
  echo '配布工程に必要なコマンドとファイルが揃っています。'
  echo 'Rogue本体のビルド・GUI/CUI配布物の作成は行っていません。'
  exit 0
fi

printf '\n========== [1/2] 両CPUのゲームをビルド ==========\n'
if [[ "$offline" -eq 1 ]]; then
  /bin/bash "$stage1_script" --offline --output-dir "$work/stage1" </dev/null
else
  /bin/bash "$stage1_script" --output-dir "$work/stage1" </dev/null
fi
# A partial Stage 1 result must never reach the packaging stage.
for name in rogue-native-arm64.tar.gz rogue-native-x86_64.tar.gz SHA256SUMS build.log; do
  [[ -s "$work/stage1/$name" ]] || {
    echo "第1段階の成果物が不足しています: $name" >&2; exit 1;
  }
done

printf '\n========== [2/2] Universal化・GUI/CUI配布物作成 ==========\n'
/bin/bash "$stage2_script" --stage1 "$work/stage1" --output-dir "$work/stage2" </dev/null

# Stage 2 validates signatures, archives, version pairing and checksums.
# Confirm the expected deliverables exist before reporting success.
for name in Rogue_for_macOS_Universal.zip SHA256SUMS; do
  [[ -s "$work/stage2/dist/$name" ]] || {
    echo "最終配布物が不足しています: $name" >&2; exit 1;
  }
done
[[ -d "$work/stage2/dist/Rogue.app" ]] || {
  echo 'Rogue.appが生成されていません。' >&2; exit 1;
}
(
  cd "$work/stage2/dist"
  shasum -a 256 -c SHA256SUMS
)

packages_verified=1
printf '\n[Git] Info.plistの版数変更のみを自動コミット\n'
/bin/bash "$commit_script" --commit

printf '\n========================================================\n'
echo '第3段階 完了：両CPUビルドからGUI・CUIの配布物作成まで成功' 
printf 'GUI配布ZIP: %s/stage2/dist/Rogue_for_macOS_Universal.zip\n' "$work"
printf 'CUI・SHA256: %s/stage2/dist/\n' "$work"
printf 'Rogue.app: %s/stage2/dist/Rogue.app\n' "$work"
printf '統合ログ: %s/build.log\n' "$work"
echo 'GitHub Actionsは使用していません。GitHubへのpush・アップロード・公開は行っていません。'
echo '署名はアドホック署名（Developer ID署名・公証ではありません）。'
echo '========================================================'

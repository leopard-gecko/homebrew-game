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
refresh_script="$repo_root/gui/build/refresh-pinned-releases.py"
commit_sources_script="$repo_root/gui/build/commit-refreshed-sources.sh"
base="$HOME/Downloads/Rogue_for_macOS_Builds"
work=''
log_pid=''
final_dir=''
check_only=0
requested_version=
version_flag=0
packages_verified=0
rollback_pending=0
refresh_report=

show_help() {
  cat <<'HELP'
Rogue for macOS — 完全ローカルビルド

ダブルクリックすると、Mac上で以下を連続実行します。
  (1) 公開済み最新Releaseを自動取得し、arm64とx86_64のRogue各11本をビルド
  (2) Universal Binaryに結合、GUI ZIP・CUI tar.gzを作成して検証

オプション:
  --check-only   macOSのツールチェーンと必要なローカルファイルを事前検査
  --set-version VERSION  バージョンを指定してビルド（例: 0.69）
                 ダブルクリック時は入力欄が表示され、Returnで現行版数を維持
                 ビルド成功後、Info.plistの版数変更だけを自動コミット
  --help         この説明を表示

出力: ~/Downloads/Rogue_for_macOS_Builds/Rogue_for_macOS_<版数>/
      GUI ZIP・CUI tar.gz・SHA256SUMS・build.log だけを保存
一時作業: システムの一時フォルダ（成功時に自動削除）
失敗時: ~/Downloads/Rogue_for_macOS_Builds/Failed_Build_日時/ にログと作業データを保持
ソースキャッシュ: ~/Library/Caches/Rogue-for-macOS/Sources/
最新Releaseの固定ソース・LICENSEはビルド成功後だけ自動コミットします。
通信できない場合はビルドを停止し、古いソースでの代替ビルドは行いません。
GitHub Actions・Releaseの作成や公開、GitHubへのpushは行いません。
HELP
}

# The final folder is stable for a given version. Prepare all four files
# before replacing any previously completed artifacts of that version.
# Existing release-ready/ and other user files are never deleted.
publish_artifacts() {
  local version="$1" final="$2" stage item
  stage="$(mktemp -d "$base/.rogue-publish.XXXXXXXX")" || return 1
  for item in Rogue_for_macOS_Universal.zip "rogue-mac-${version}.tar.gz" SHA256SUMS; do
    cp "$work/stage2/dist/$item" "$stage/$item" || { rm -rf "$stage"; return 1; }
  done
  cp "$work/build.log" "$stage/build.log" || { rm -rf "$stage"; return 1; }
  (cd "$stage" && shasum -a 256 -c SHA256SUMS) || { rm -rf "$stage"; return 1; }
  if [[ -e "$final" || -L "$final" ]]; then
    [[ -d "$final" && ! -L "$final" ]] || {
      echo "配布先にディレクトリ以外のものがあります: $final" >&2
      rm -rf "$stage"; return 1
    }
  else
    mkdir -m 700 "$final" || { rm -rf "$stage"; return 1; }
  fi
  # Repeated builds of the SAME version replace only these known files.
  # Move the checksum last: incomplete updates must fail Release checks.
  for item in Rogue_for_macOS_Universal.zip "rogue-mac-${version}.tar.gz" build.log SHA256SUMS; do
    if [[ -d "$final/$item" && ! -L "$final/$item" ]]; then
      echo "配布先の同名項目がディレクトリです: $final/$item" >&2
      rm -rf "$stage"; return 1
    fi
  done
  for item in Rogue_for_macOS_Universal.zip "rogue-mac-${version}.tar.gz" build.log SHA256SUMS; do
    mv -f "$stage/$item" "$final/$item" || { rm -rf "$stage"; return 1; }
  done
  rmdir "$stage" || return 1
  return 0
}

# Intermediate data are only copied into Downloads when a build fails.
# Preserve it there for error diagnosis; successful runs leave no stage folders.
retain_failed_work() {
  [[ -n "$work" && -d "$work" ]] || return 0
  local failed stamp index
  stamp="$(date +%Y%m%d_%H%M%S)"
  failed="$base/Failed_Build_${stamp}"
  index=2
  while [[ -e "$failed" || -L "$failed" ]]; do
    failed="$base/Failed_Build_${stamp}_${index}"
    index=$((index + 1))
  done
  if mv "$work" "$failed"; then
    printf '失敗時のログ・作業データ: %s/\n' "$failed" >&2
  else
    printf '失敗時の作業データを移動できませんでした: %s\n' "$work" >&2
  fi
}

finish() {
  local status=$?
  trap - EXIT
  if [[ "$status" -ne 0 ]]; then
    # Restore source pin/LICENSE updates if the build itself failed. A failure
    # after packaging/commit retains the matching changes for manual review.
    if [[ "$rollback_pending" -eq 1 && -n "$refresh_report" && -f "$refresh_report" ]]; then
      printf '\n[復旧] ビルドに失敗したため、ゲームソースの固定指定・LICENSEを元に戻します。\n' >&2
      if python3 "$refresh_script" --rollback --changes-file "$refresh_report"; then
        echo '更新前の固定ソース・LICENSEに復旧しました。' >&2
      else
        echo '自動復旧に失敗しました。変更されたファイルを確認してください。' >&2
      fi
    fi
    if [[ "$packages_verified" -eq 1 ]]; then
      echo 'GUI/CUI配布物は作成済みですが、Gitのコミット処理が失敗しました。' >&2
      echo '作業データを保持します。Gitのメッセージを確認してください。' >&2
    fi
    printf 'ローカルビルドでエラーが発生しました（終了コード %s）。\n' "$status" >&2
    echo '途中の成果物は公開・アップロードされません。' >&2
  fi

  # Close the named pipe and wait until tee has flushed the COMPLETE log.
  # A live process-substitution tee could otherwise copy a truncated log.
  if [[ -n "$log_pid" ]]; then
    exec 1>&3 2>&4
    wait "$log_pid" || true
    log_pid=''
    rm -f "$work/.build-log.pipe"
  fi

  if [[ "$status" -eq 0 && "$check_only" -eq 0 ]]; then
    if publish_artifacts "$current_version" "$final_dir"; then
      printf '\nGUI版・CUI版のローカルビルドが完了しました。\n'
      printf '配布ファイル・ログ: %s/\n' "$final_dir"
      echo '成功したビルドの中間ファイルは削除しました。'
      rm -rf "$work"
    else
      status=1
      echo '最終配布フォルダへの保存に失敗しました。元の作業データを保持します。' >&2
      retain_failed_work
    fi
  elif [[ "$status" -eq 0 ]]; then
    echo 'ローカルビルドの事前検査が完了しました（作業データは削除）。'
    [[ -z "$work" ]] || rm -rf "$work"
  else
    retain_failed_work
  fi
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
  echo '--check-onlyでは版数変更は使用できません。' >&2; exit 2;
}

[[ "$(uname -s)" == Darwin ]] || { echo 'このビルドはmacOS専用です。' >&2; exit 2; }
# Use only Apple-provided tools so a Homebrew shell environment cannot
# silently change compiler architecture or link against third-party runtimes.
export PATH='/usr/bin:/bin:/usr/sbin:/sbin'
for script in "$stage1_script" "$stage2_script" "$commit_script" "$commit_sources_script"; do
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
  "$refresh_script" \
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
# Do NOT create Stage1/Stage2/Stage3 folders under Downloads. Keep all
# intermediate sources, CPU slices and verification copies in a private temp.
work="$(mktemp -d "${TMPDIR:-/tmp}/rogue-macos-build.XXXXXXXX")"
# Avoid process-substitution log races: tee writes through a FIFO, and the
# EXIT handler waits for tee to flush before publishing build.log.
mkfifo "$work/.build-log.pipe"
exec 3>&1 4>&2
tee "$work/build.log" < "$work/.build-log.pipe" >&3 &
log_pid=$!
exec > "$work/.build-log.pipe" 2>&1
final_dir="$base/Rogue_for_macOS_$current_version"
printf '=== Rogue for macOS / 完全ローカルビルド・第3段階 ===\n'
printf '一時作業フォルダ: %s\n' "$work"
printf '完成品の保存先: %s\n' "$final_dir"
printf 'ソースフォルダ: %s\n' "$repo_root"
printf 'バージョン: %s\n' "$current_version"
echo 'モード: 公開済みの最新Releaseを必ず取得してビルド（更新失敗時は停止）'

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

# The public latest Release for every game is required. Never silently
# fall back to a stale pin. The manifest is refreshed before both CPU builds.
refresh_report="$work/refreshed-game-sources.json"
rollback_pending=1
python3 "$refresh_script" --changes-file "$refresh_report"

printf '\n========== [1/2] 両CPUのゲームをビルド ==========\n'
/bin/bash "$stage1_script" --output-dir "$work/stage1" </dev/null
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
rollback_pending=0
printf '\n[Git] Info.plistの版数変更のみを自動コミット\n'
/bin/bash "$commit_script" --commit
/bin/bash "$commit_sources_script" "$refresh_report"

printf '\n=============================================\n'
echo '両CPUビルド、GUI・CUI配布物作成、Gitコミットが成功しました。'
printf '完成品の保存先: %s/\n' "$final_dir"
echo 'GitHubへのpush・Release作成は行っていません。'
echo '署名はアドホック署名（Developer ID署名・公証ではありません）。'
echo '============================================='

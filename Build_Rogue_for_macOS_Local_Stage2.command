#!/bin/bash
# Rogue for macOS: Stage 2 - package last local Stage 1 native builds.
# No GitHub Actions, artifacts, release operations, or source downloads.
# Usage: double-click, or bash Build_Rogue_for_macOS_Local_Stage2.command [--stage1 DIR] [--check-only]
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build="$repo_root/gui/build"
base="$HOME/Downloads/Rogue_for_macOS_Builds"
stage1=''
check_only=0
work=''
requested_work=''

show_help() {
  cat <<'HELP'
Rogue for macOS - 完全ローカルビルド 第2段階

第1段階でビルドしたCPU別バイナリを再利用して、Mac上で以下を生成します。
  - arm64+x86_64のUniversal Rogue 10本
  - Rogue.app（アドホック署名・検証済み）
  - Rogue_for_macOS_Universal.zip（案内書・README・LICENSE同梱）
  - rogue-mac-0.xx.tar.gz（CUI版）

使い方:
  ダブルクリック     最新のLocal_Stage1_日時フォルダを使用
  --stage1 DIR     使用する第1段階の成果物フォルダを指定
  --output-dir DIR 出力先を明示（第3段階の統合スクリプト用）
  --check-only     第1段階の成果物・ソース指定・macOSツールを検証するだけ
  --help           この説明

出力先: ~/Downloads/Rogue_for_macOS_Builds/Local_Stage2_日時/
GitHub Actions・GitHubへのアップロード・Release公開は行いません。
HELP
}

finish() {
  local result=$?
  trap - EXIT
  printf '\n'
  if [[ "$result" -eq 0 ]]; then
    echo '第2段階の処理が正常に終了しました。'
  else
    echo "第2段階でエラーが発生しました（終了コード $result）。" >&2
    [[ -z "$work" ]] || echo "ログ: $work/build.log" >&2
    echo '途中の成果物は公開されません。' >&2
  fi
  if [[ -t 0 ]]; then
    printf 'Returnキーで終了します: '
    read -r _answer || true
  fi
  exit "$result"
}
trap finish EXIT

while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --stage1)
      [[ "$#" -ge 2 && -n "$2" ]] || { echo '--stage1 にはディレクトリを指定してください。' >&2; exit 2; }
      stage1="$2"; shift 2 ;;
    --output-dir)
      [[ "$#" -ge 2 && -n "$2" && -z "$requested_work" ]] || {
        echo '--output-dir は一度だけ、出力先ディレクトリとともに指定してください。' >&2; exit 2;
      }
      requested_work="$2"; shift 2 ;;
    --check-only) check_only=1; shift ;;
    --help|-h) trap - EXIT; show_help; exit 0 ;;
    *) echo "不明な引数: $1" >&2; show_help >&2; exit 2 ;;
  esac
done

[[ "$(uname -s)" == Darwin ]] || { echo '第2段階はmacOSで実行してください。' >&2; exit 2; }
export PATH='/usr/bin:/bin:/usr/sbin:/sbin'
unset TARGET_ARCH ARCHFLAGS CC CXX CFLAGS CXXFLAGS CPPFLAGS LDFLAGS SDKROOT MACOSX_DEPLOYMENT_TARGET || true
for cmd in python3 shasum tar ditto osacompile lipo otool file codesign plutil make arch git; do
  command -v "$cmd" >/dev/null || { echo "必要なmacOSコマンドがありません: $cmd" >&2; exit 2; }
done
for path in "$build/verify-local-stage1.py" "$build/merge-universal.sh" \
  "$build/package-app.sh" "$build/verify-app.sh" "$build/package-cui.sh" \
  "$build/verify-version-pair.sh" "$build/verify-package-docs.py"; do
  [[ -s "$path" ]] || { echo "必要なビルドファイルがありません: $path" >&2; exit 2; }
done
mkdir -p "$base"
if [[ -z "$stage1" ]]; then
  # Pick the lexically latest Stage 1 directory. Do NOT fall back to an older
  # success if the latest build is incomplete: that would package stale games.
  while IFS= read -r candidate; do
    [[ -d "$candidate" ]] || continue
    stage1="$candidate"
    break
  done < <(find "$base" -maxdepth 1 -mindepth 1 -type d -name 'Local_Stage1_*' -print | LC_ALL=C sort -r)
  [[ -n "$stage1" ]] || {
    echo '第1段階のビルド結果が見つかりません。先に第1段階を実行してください。' >&2; exit 1;
  }
fi
[[ -d "$stage1" ]] || { echo "指定された第1段階のフォルダがありません: $stage1" >&2; exit 1; }
stage1="$(cd "$stage1" && pwd)"

if [[ -n "$requested_work" ]]; then
  [[ "$requested_work" == /* ]] || { echo '--output-dir は絶対パスを指定してください。' >&2; exit 2; }
  [[ ! -e "$requested_work" && ! -L "$requested_work" ]] || {
    echo "出力先が既に存在しています: $requested_work" >&2; exit 2;
  }
  [[ -d "$(dirname "$requested_work")" ]] || {
    echo "出力先の親ディレクトリがありません: $requested_work" >&2; exit 2;
  }
  [[ "$requested_work" != "$stage1" && "$requested_work" != "$stage1/"* ]] || {
    echo '第2段階の出力先は第1段階の入力フォルダと分離してください。' >&2; exit 2;
  }
  work="$requested_work"
else
  stamp="$(date +%Y%m%d_%H%M%S)"
  work="$base/Local_Stage2_$stamp"
  index=2
  while [[ -e "$work" ]]; do
    work="${base}/Local_Stage2_${stamp}_$index"
    index=$((index + 1))
  done
fi
mkdir -m 700 "$work"
exec > >(tee -a "$work/build.log") 2>&1
printf '=== Rogue for macOS / ローカル第2段階 ===\n'
printf '入力（第1段階）: %s\n' "$stage1"
printf '出力（第2段階）: %s\n' "$work"

printf '\n[1/5] 第1段階のチェックサム、固定ソース、ゲームの個数を照合\n'
python3 "$build/verify-local-stage1.py" "$stage1" "$work/native"

if [[ "$check_only" -eq 1 ]]; then
  echo '事前検査に成功しました。GUI/CUI配布ファイルはまだ作成していません。'
  exit 0
fi

printf '\n[2/5] Universal Binary 10本へ結合し、依存ライブラリを検証\n'
bash "$build/merge-universal.sh" "$work/native/arm64" "$work/native/x86_64" "$work/universal"
bash "$build/verify-universal-input.sh" "$work/universal"
mkdir -p "$work/archives"
tar -czf "$work/archives/Rogue_for_macOS_Universal_Binaries.tar.gz" -C "$work/universal" .

printf '\n[3/5] Rogue.appをコンパイル、署名してGUI ZIPを作成\n'
mkdir -p "$work/dist"
bash "$build/package-app.sh" "$work/universal" "$work/dist"

printf '\n[4/5] CUI tar.gzを作成し、GUIとのバージョンを照合\n'
mkdir -p "$work/cui"
bash "$build/package-cui.sh" "$work/cui"
version="$(python3 - "$repo_root/gui/Info.plist" <<'PY_VERSION'
import plistlib,sys
with open(sys.argv[1], 'rb') as f: data=plistlib.load(f)
print(data['CFBundleShortVersionString'])
PY_VERSION
)"
cui="$work/cui/rogue-mac-${version}.tar.gz"
[[ -s "$cui" ]] || { echo 'CUI配布ファイルが作成されていません。' >&2; exit 1; }
bash "$build/verify-version-pair.sh" "$work/dist/Rogue.app" "$cui"
cp "$cui" "$work/dist/"

printf '\n[5/5] ZIPの再展開、署名・添付文書・チェックサムの最終検査\n'
mkdir -p "$work/zip-check"
ditto -x -k "$work/dist/Rogue_for_macOS_Universal.zip" "$work/zip-check"
bash "$build/verify-app.sh" "$work/zip-check/Rogue.app"
python3 "$build/verify-package-docs.py" "$work/dist/Rogue_for_macOS_Universal.zip"
(
  cd "$work/dist"
  shasum -a 256 "Rogue_for_macOS_Universal.zip" "rogue-mac-${version}.tar.gz" > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)

printf '\n=========================================================\n'
printf '第2段階 完了: Rogue for macOS %s\n' "$version"
printf 'GUI: %s\n' "$work/dist/Rogue_for_macOS_Universal.zip"
printf 'CUI: %s\n' "$work/dist/rogue-mac-${version}.tar.gz"
printf 'Macアプリ実体: %s\n' "$work/dist/Rogue.app"
printf 'チェックサム: %s\n' "$work/dist/SHA256SUMS"
printf 'ログ: %s\n' "$work/build.log"
printf 'Universalバイナリ: %s\n' "$work/archives/Rogue_for_macOS_Universal_Binaries.tar.gz"
printf 'アドホック署名です。Developer ID署名・公証は行っていません。\n'
printf 'GitHub Actions・Release作成・公開は行っていません。\n'
printf '=========================================================\n'

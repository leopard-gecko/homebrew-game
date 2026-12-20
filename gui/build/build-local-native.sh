#!/bin/bash
# Rogue for macOS: Stage 1 - build both CPU variants locally on Apple silicon.
# This script does not use GitHub Actions, package Rogue.app, or publish releases.
# Internal usage: bash gui/build/build-local-native.sh [--check-only] [--offline]
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
manifest="$repo_root/gui/build/sources.json"
builder="$repo_root/gui/build/build-rogues.sh"
cache_helper="$repo_root/gui/build/source-cache.sh"
binaries="$repo_root/gui/build/binaries.txt"
check_only=0
offline=0
work=''
requested_work=''

show_help() {
  cat <<'HELP'
Rogue for macOS - 完全ローカルビルド 第1段階

内部処理: Apple Silicon Macでネイティブの開発ツールを使用し、arm64版・x86_64版をそれぞれ10本作成

  --check-only  Xcode/CLTの両CPU向けコンパイルを検査（ソース取得や本体ビルドなし）
  --offline     取得済みソースだけを使用（GitHubへの通信なし）
  --output-dir DIR  出力先を明示（第3段階の統合スクリプト用）
  --help        この説明を表示

出力: ~/Downloads/Rogue_for_macOS_Builds/Local_Stage1_日時/
ソースキャッシュ: ~/Library/Caches/Rogue-for-macOS/Sources/
GUI/CUI配布物の作成・GitHub Actions・Release操作は行いません。
HELP
}

finish() {
  local result=$?
  trap - EXIT
  printf '\n'
  if [[ "$result" -eq 0 ]]; then
    printf '第1段階の処理が終了しました。\n'
  else
    printf '第1段階でエラーが発生しました（終了コード %s）。\n' "$result" >&2
    [[ -z "$work" ]] || printf 'ログ: %s/build.log\n' "$work" >&2
    printf '途中の成果物は自動公開されません。\n' >&2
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
    --check-only) check_only=1; shift ;;
    --offline) offline=1; shift ;;
    --output-dir)
      [[ "$#" -ge 2 && -n "$2" && -z "$requested_work" ]] || {
        echo '--output-dir は一度だけ、出力先ディレクトリとともに指定してください。' >&2; exit 2;
      }
      requested_work="$2"; shift 2 ;;
    --help|-h) trap - EXIT; show_help; exit 0 ;;
    *) printf '不明な引数: %s\n' "$1" >&2; show_help >&2; exit 2 ;;
  esac
done

[[ "$(uname -s)" == Darwin ]] || { echo 'この処理はmacOS専用です。' >&2; exit 2; }
for path in "$manifest" "$builder" "$cache_helper" "$binaries"; do
  [[ -s "$path" ]] || { printf '必要なファイルがありません: %s\n' "$path" >&2; exit 2; }
done

source "$cache_helper"

# Use Apple's native arm64 development tools for BOTH targets. With some
# versions of Command Line Tools (notably Xcode/CLT 27), libxcrun.dylib has
# no x86_64 slice: launching /usr/bin/cc under Rosetta fails before compilation.
# Native arm64 clang can cross-compile with -arch x86_64; no Intel xcrun needed.
export PATH='/usr/bin:/bin:/usr/sbin:/sbin'
unset TARGET_ARCH ARCHFLAGS CC CXX CFLAGS CXXFLAGS CPPFLAGS LDFLAGS SDKROOT MACOSX_DEPLOYMENT_TARGET || true
# Match Rogue.app's LSMinimumSystemVersion and keep the Intel target below
# macOS 27, where Xcode's standard architecture selection omits x86_64.
MACOSX_DEPLOYMENT_TARGET=11.0
export MACOSX_DEPLOYMENT_TARGET
for tool in git make cc python3 file lipo nm otool tar shasum cmp arch xcode-select; do
  command -v "$tool" >/dev/null || { echo "必要なコマンドがありません: $tool" >&2; exit 2; }
done
xcode-select -p >/dev/null 2>&1 || {
  echo 'XcodeまたはXcode Command Line Toolsが必要です。xcode-select --install を実行してください。' >&2
  exit 2
}

# Run the host tools natively as arm64, even if the invoking Terminal is
# running under Rosetta. Cross-compiling x86_64 does not require Rosetta.
if ! /usr/bin/arch -arm64 /bin/bash -c '[[ "$(uname -m)" == arm64 ]]' 2>/dev/null; then
  echo 'Apple Silicon (arm64) のMacで実行してください。' >&2; exit 2
fi

base="$HOME/Downloads/Rogue_for_macOS_Builds"
mkdir -p "$base"
chmod 700 "$base"
if [[ -n "$requested_work" ]]; then
  # Stage 3 passes an absolute, previously unused path inside its own work dir.
  [[ "$requested_work" == /* ]] || { echo '--output-dir は絶対パスを指定してください。' >&2; exit 2; }
  [[ ! -e "$requested_work" && ! -L "$requested_work" ]] || {
    echo "出力先が既に存在しています: $requested_work" >&2; exit 2;
  }
  [[ -d "$(dirname "$requested_work")" ]] || {
    echo "出力先の親ディレクトリがありません: $requested_work" >&2; exit 2;
  }
  work="$requested_work"
else
  stamp="$(date +%Y%m%d_%H%M%S)"
  work="$base/Local_Stage1_${stamp}"
  index=2
  while [[ -e "$work" ]]; do
    work="${base}/Local_Stage1_${stamp}_${index}"
    index=$((index + 1))
  done
fi
mkdir -m 700 "$work"
exec > >(tee -a "$work/build.log") 2>&1
version="$(python3 - "$repo_root/gui/Info.plist" <<'PY_VERSION'
import plistlib, sys
with open(sys.argv[1], 'rb') as f:
    info = plistlib.load(f)
print(info['CFBundleShortVersionString'])
PY_VERSION
)"
printf '=== Rogue for macOS %s / ローカル第1段階 ===\n' "$version"
printf '作業ディレクトリ: %s\n' "$work"
printf 'Xcode選択先: %s\n' "$(xcode-select -p)"
printf 'macOS: %s\n' "$(sw_vers -productVersion)"
printf 'ビルドホスト: %s / 対象CPU: arm64・x86_64（ネイティブarm64からクロスコンパイル）\n' \
  "$(/usr/bin/arch -arm64 /usr/bin/uname -m)"
if /usr/bin/arch -x86_64 /bin/bash -c 'exit 0' >/dev/null 2>&1; then
  echo 'Rosetta: 利用可能（ビルドには不要。Intel版の動作確認で使用可能）'
else
  echo 'Rosetta: 未導入または利用不可（ビルドには不要。Intel版の動作確認には必要）'
fi
printf '最小macOS対象: %s\n' "$MACOSX_DEPLOYMENT_TARGET"

# Compiler and linker execute natively as arm64 for BOTH Mach-O targets.
# Explicit -arch also prevents the host CPU from silently becoming the target.
# The game builder passes matching flags through make's CC variable.
mkdir -p "$work/toolchain"
printf '%s\n' 'int main(void) { return 0; }' > "$work/toolchain/probe.c"
for target in arm64 x86_64; do
  printf '\nツールチェーン検査: %s\n' "$target"
  if ! /usr/bin/arch -arm64 /usr/bin/cc -arch "$target" \
    -mmacosx-version-min="$MACOSX_DEPLOYMENT_TARGET" \
    "$work/toolchain/probe.c" -o "$work/toolchain/probe-$target"; then
    printf 'Appleの開発ツールで%s向けにコンパイルできません。\n' "$target" >&2
    echo '現在のXcode/Command Line ToolsとmacOS SDKが両CPUに対応しているか確認してください。' >&2
    exit 1
  fi
  actual="$(/usr/bin/lipo -archs "$work/toolchain/probe-$target")"
  if [[ "$actual" != "$target" ]]; then
    printf 'コンパイラの出力アーキテクチャが異なります: %s (期待: %s)\n' "$actual" "$target" >&2
    echo '誤ったバイナリを作らないため停止します。' >&2
    exit 1
  fi
  printf 'コンパイル成功: %s (-arch %s)\n' "$actual" "$target"
done

if [[ "$check_only" -eq 1 ]]; then
  printf '\n環境検査に成功しました。実際のゲームはビルドしていません。\n'
  exit 0
fi

# Fail on invalid/mutated source definitions before touching the cache.
python3 - "$manifest" > "$work/pinned-sources.tsv" <<'PY_MANIFEST'
import json, re, sys
from pathlib import Path
p = Path(sys.argv[1])
m = json.loads(p.read_text(encoding='utf-8'))
if m.get('schema') != 1:
    raise SystemExit('sources.json: unsupported schema')
keys = ['54', 'c3', 'dos', '52', '53', '36', '34', 'c2', 'c2j', 'he']
if set(m['sources']) != set(keys):
    raise SystemExit('sources.json: expected exactly ten Rogue source entries')
for key in keys:
    item = m['sources'][key]
    repo, commit = item['repository'], item['commit']
    if not re.fullmatch(r'leopard-gecko/[A-Za-z0-9_.-]+', repo):
        raise SystemExit(f'invalid source repository for {key}: {repo}')
    if not re.fullmatch(r'[a-f0-9]{40}', commit):
        raise SystemExit(f'invalid source commit for {key}: {commit}')
    print(key, repo, commit, sep='\t')
PY_MANIFEST

cache_root="${ROGUE_SOURCE_CACHE:-$HOME/Library/Caches/Rogue-for-macOS/Sources}"
mkdir -p "$cache_root"
cache_root="$(cd "$cache_root" && pwd)"
export ROGUE_SOURCE_CACHE="$cache_root"
printf '\nソースキャッシュ: %s\n' "$cache_root"

# GitHub is used only for FIRST download of each pinned source, not for any
# build. Once cached, even --offline works. Download into a temporary path
# and move atomically so network errors cannot leave a usable-looking cache.
while IFS="$(printf '\t')" read -r key repo sha; do
  [[ -n "$key" ]] || continue
  remote="https://github.com/${repo}.git"
  cache="$(rogue_source_cache_path "$cache_root" "$key" "$repo")" || exit 1
  if [[ "$cache" != "$cache_root/$key.git" && -d "$cache_root/$key.git" ]]; then
    printf '旧リポジトリのキャッシュを保持し、新しい取得先を使用: %s\n' "$cache"
  fi
  if [[ ! -d "$cache" ]]; then
    if [[ "$offline" -eq 1 ]]; then
      printf '未取得のソースです (--offline): %s\n' "$repo" >&2; exit 1
    fi
    printf '\n初回取得: %s\n' "$repo"
    success=0
    for attempt in 1 2 3; do
      temp="$(mktemp -d "$cache_root/.download-${key}.XXXXXX")"
      if git clone --mirror --quiet "$remote" "$temp"; then
        mv "$temp" "$cache"
        success=1
        break
      fi
      rm -rf "$temp"
      printf '取得失敗 (%s/3): %s\n' "$attempt" "$repo" >&2
      [[ "$attempt" -eq 3 ]] || sleep "$((attempt * 2))"
    done
    [[ "$success" -eq 1 ]] || { printf 'GitHubから取得できません: %s\n' "$repo" >&2; exit 1; }
  fi
  [[ "$(git --git-dir="$cache" rev-parse --is-bare-repository)" == true ]] || {
    printf 'ソースキャッシュがgitリポジトリではありません: %s\n' "$cache" >&2; exit 1
  }
  actual_remote="$(git --git-dir="$cache" remote get-url origin)"
  [[ "$actual_remote" == "$remote" ]] || {
    printf 'ソースキャッシュの取得元が一致しません: %s\n' "$cache" >&2; exit 1
  }
  if ! git --git-dir="$cache" cat-file -e "${sha}^{commit}" 2>/dev/null; then
    if [[ "$offline" -eq 1 ]]; then
      printf 'キャッシュに指定コミットがありません (--offline): %s %s\n' "$repo" "$sha" >&2
      exit 1
    fi
    printf '\n固定コミットをキャッシュに補充: %s\n' "$repo"
    success=0
    for attempt in 1 2 3; do
      if git --git-dir="$cache" fetch --quiet origin && \
        git --git-dir="$cache" cat-file -e "${sha}^{commit}" 2>/dev/null; then
        success=1
        break
      fi
      printf '再取得失敗 (%s/3): %s\n' "$attempt" "$repo" >&2
      [[ "$attempt" -eq 3 ]] || sleep "$((attempt * 2))"
    done
    [[ "$success" -eq 1 ]] || { printf '固定コミットを取得できません: %s %s\n' "$repo" "$sha" >&2; exit 1; }
  fi
  actual_sha="$(git --git-dir="$cache" rev-parse "${sha}^{commit}")"
  [[ "$actual_sha" == "$sha" ]] || {
    printf '固定コミットの照合に失敗: %s\n' "$repo" >&2; exit 1
  }
  printf 'キャッシュ確認: %-8s %s\n' "$key" "${sha:0:12}"
done < "$work/pinned-sources.tsv"

printf '\n[1/2] arm64版Rogue 11本をビルド\n'
mkdir -p "$work/native"
/usr/bin/arch -arm64 /bin/bash "$builder" arm64 "$work/native/arm64"

printf '\n[2/2] x86_64版Rogue 11本をarm64ツールチェーンからクロスビルド\n'
/usr/bin/arch -arm64 /bin/bash "$builder" x86_64 "$work/native/x86_64"

cmp "$work/native/arm64/source-commits.tsv" "$work/native/x86_64/source-commits.tsv" || {
  echo '二つのCPU用ビルドでソースのコミットが異なります。' >&2; exit 1
}
for target in arm64 x86_64; do
  (
    cd "$work/native/$target"
    tar -czf "$work/rogue-native-${target}.tar.gz" .
  )
  printf '作成: %s\n' "$work/rogue-native-${target}.tar.gz"
done
(
  cd "$work"
  shasum -a 256 rogue-native-arm64.tar.gz rogue-native-x86_64.tar.gz > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)
printf '\n=============================================\n'
printf '第1段階 完了: CPU別のRogue実行ファイル 各11本\n'
printf 'arm64:  %s\n' "$work/native/arm64"
printf 'x86_64: %s\n' "$work/native/x86_64"
printf 'ログ:    %s\n' "$work/build.log"
printf 'GitHub Actions・GUI配布ZIP・CUI配布tar.gz・Releaseは使用していません。\n'
printf '次の段階でUniversal結合と配布物作成を行います。\n'
printf '=============================================\n'

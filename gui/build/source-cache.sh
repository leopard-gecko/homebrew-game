#!/usr/bin/env bash
# Select a source mirror without overwriting a mirror of another repository.
# Reuse historical <key>.git caches only when their origin matches. New
# downloads use repository-qualified names, so replacement ports can coexist.
rogue_source_cache_path() {
  local root="$1" key="$2" repo="$3"
  local legacy="$root/${key}.git"
  local scoped="$root/${key}--${repo##*/}.git"
  local expected="https://github.com/${repo}.git"
  local origin

  if [[ -e "$legacy" || -L "$legacy" ]]; then
    if [[ -L "$legacy" || ! -d "$legacy" ]]; then
      printf 'ソースキャッシュの形式が不正です: %s\n' "$legacy" >&2
      return 1
    fi
    if [[ "$(git --git-dir="$legacy" rev-parse --is-bare-repository 2>/dev/null || true)" != true ]]; then
      printf 'ソースキャッシュがbare Gitリポジトリではありません: %s\n' "$legacy" >&2
      return 1
    fi
    origin="$(git --git-dir="$legacy" remote get-url origin 2>/dev/null)" || {
      printf 'ソースキャッシュの取得元を確認できません: %s\n' "$legacy" >&2
      return 1
    }
    if [[ "$origin" == "$expected" ]]; then
      printf '%s\n' "$legacy"
      return 0
    fi
  fi

  # A changed repository gets its own cache; leave the old mirror untouched.
  # Never trust a symlink at the destination, even on the first download.
  if [[ -L "$scoped" || ( -e "$scoped" && ! -d "$scoped" ) ]]; then
    printf '新しいソースキャッシュの形式が不正です: %s\n' "$scoped" >&2
    return 1
  fi
  printf '%s\n' "$scoped"
}

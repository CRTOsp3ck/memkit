# Git helpers. Ignore lines go in the repo's info/exclude file only, never in a .gitignore.

# mk_git_exclude <repo-dir> <pattern>...: prints added|already<TAB><pattern> for each pattern.
mk_git_exclude() {
  [ $# -ge 2 ] || { echo "usage: memkit.sh git-exclude <repo-dir> <pattern>..." >&2; return 2; }
  local repo="$1" p file
  shift
  if ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
    echo "memkit: not a git repository: $repo" >&2
    return 1
  fi
  file=$(git -C "$repo" rev-parse --git-path info/exclude) || return 1
  case "$file" in /*|[A-Za-z]:*) ;; *) file="$repo/$file" ;; esac
  for p in "$@"; do
    if git -C "$repo" check-ignore -q -- "$p" || { [ -f "$file" ] && grep -Fxq -- "$p" "$file"; }; then
      printf 'already\t%s\n' "$p"
      continue
    fi
    mkdir -p -- "$(dirname "$file")" || return 1
    # A last line without a newline would swallow the new pattern.
    if [ -s "$file" ] && [ -n "$(tail -c 1 "$file")" ]; then printf '\n' >> "$file" || return 1; fi
    printf '%s\n' "$p" >> "$file" || { echo "memkit: could not write $file" >&2; return 1; }
    printf 'added\t%s\n' "$p"
  done
  return 0
}

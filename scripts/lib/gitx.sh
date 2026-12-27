# Git helpers. Ignore lines go in the repo's info/exclude file only, never in a .gitignore.

# _mk_in_work_tree <dir>: succeeds when the folder is inside a git work tree (the repo top or any folder in it).
_mk_in_work_tree() {
  [ "$(git -C "$1" rev-parse --is-inside-work-tree 2>/dev/null)" = true ]
}

# mk_git_exclude <dir> <pattern>...: prints added|already<TAB><pattern> for each pattern. The line goes in the
# exclude file of the repo that holds <dir>, with <dir>'s path from the repo top in front of the pattern
# (git rev-parse --show-prefix), because exclude patterns match from the repo top. At the repo top the pattern
# is written as given.
mk_git_exclude() {
  [ $# -ge 2 ] || { echo "usage: memkit.sh git-exclude <repo-dir> <pattern>..." >&2; return 2; }
  local repo="$1" p file prefix line
  shift
  if ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
    echo "memkit: not a git repository: $repo" >&2
    return 1
  fi
  file=$(git -C "$repo" rev-parse --git-path info/exclude) || return 1
  case "$file" in /*|[A-Za-z]:*) ;; *) file="$repo/$file" ;; esac
  prefix=$(git -C "$repo" rev-parse --show-prefix 2>/dev/null) || prefix=""
  for p in "$@"; do
    line="$prefix$p"
    if git -C "$repo" check-ignore -q -- "$p" || { [ -f "$file" ] && grep -Fxq -- "$line" "$file"; }; then
      printf 'already\t%s\n' "$p"
      continue
    fi
    mkdir -p -- "$(dirname "$file")" || return 1
    # A last line without a newline would swallow the new pattern.
    if [ -s "$file" ] && [ -n "$(tail -c 1 "$file")" ]; then printf '\n' >> "$file" || return 1; fi
    printf '%s\n' "$line" >> "$file" || { echo "memkit: could not write $file" >&2; return 1; }
    printf 'added\t%s\n' "$p"
  done
  return 0
}

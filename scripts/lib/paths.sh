# Path helpers. Portable to bash 3.2 and Git Bash.

mk_projects_dir() {
  printf '%s\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
}

# Claude Code's folder name for a launch path: every non-alphanumeric becomes "-".
mk_slug() {
  printf '%s\n' "$1" | sed 's/[^A-Za-z0-9]/-/g'
}

# A form used only for comparing paths.
mk_norm_path() {
  local p letter rest
  p=$(printf '%s' "$1" | sed -e 's#\\#/#g' -e 's#//*#/#g')
  if [[ "$p" =~ ^([A-Za-z]):(/.*)?$ ]]; then
    letter=$(printf '%s' "${BASH_REMATCH[1]}" | tr 'A-Z' 'a-z')
    rest="${BASH_REMATCH[2]}"
    p="/$letter$rest"
  fi
  p=$(printf '%s' "$p" | sed 's#/*$##')
  [ -z "$p" ] && p="/"
  printf '%s\n' "$p"
}

# mk_rel_path <root> <path>: "." if equal, relative path if inside, exit 1 if outside.
mk_rel_path() {
  local r p prefix
  r=$(mk_norm_path "$1")
  p=$(mk_norm_path "$2")
  if [ "$r" = "$p" ]; then
    printf '.\n'
    return 0
  fi
  prefix="$r/"
  [ "$r" = "/" ] && prefix="/"
  case "$p" in
    "$prefix"*) printf '%s\n' "${p#"$prefix"}" ;;
    *) return 1 ;;
  esac
}

# Name of the hidden folder that holds <session-id>.jsonl.
mk_find_session_dir() {
  local d
  for d in "$(mk_projects_dir)"/*/; do
    if [ -f "${d}$1.jsonl" ]; then
      d="${d%/}"
      printf '%s\n' "${d##*/}"
      return 0
    fi
  done
  return 1
}

# Relative paths of git repos at depth 1-2 under <root>; "." first if root is one.
mk_child_repos() {
  local root="${1%/}" a b
  [ -e "$root/.git" ] && printf '.\n'
  for a in "$root"/*/; do
    [ -d "$a" ] || continue
    a="${a%/}"
    [ "${a##*/}" = "node_modules" ] && continue
    [ -e "$a/.git" ] && printf '%s\n' "${a##*/}"
    for b in "$a"/*/; do
      [ -d "$b" ] || continue
      b="${b%/}"
      [ "${b##*/}" = "node_modules" ] && continue
      [ -e "$b/.git" ] && printf '%s\n' "${a##*/}/${b##*/}"
    done
  done
  return 0
}

# mk_abs_path <dir>: a relative path to an existing folder becomes absolute; anything else is unchanged.
mk_abs_path() {
  local abs
  case "$1" in /*|[A-Za-z]:*) printf '%s\n' "$1"; return 0 ;; esac
  if [ -d "$1" ] && abs=$(cd -- "$1" 2>/dev/null && pwd); then
    printf '%s\n' "$abs"
  else
    printf '%s\n' "$1"
  fi
}

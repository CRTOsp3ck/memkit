# Path helpers. Portable to bash 3.2 and Git Bash.

# _mk_config_dir: the Claude config folder: the one the projects folder and the user settings.json sit in.
_mk_config_dir() {
  printf '%s\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
}

mk_projects_dir() {
  printf '%s\n' "$(_mk_config_dir)/projects"
}

# _mk_stamp: the time stamp in backup folder and pack names, YYYYmmdd-HHMMSS. MEMKIT_STAMP is a test seam,
# read only here, so tests can fix the clock; a value not in that form is ignored.
_mk_stamp() {
  case "${MEMKIT_STAMP:-}" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]) printf '%s\n' "$MEMKIT_STAMP" ;;
    *) date +%Y%m%d-%H%M%S ;;
  esac
}

# _mk_json_unescape_into <text>: sets MK_R to the text of a JSON string value with \\ turned into \ and then \"
# into " (in valid JSON a backslash made by the first step is never followed by a quote). Pure shell.
_mk_json_unescape_into() {
  local x="$1" b='\' q='"'
  local p1="$b$b" p2="$b$q"
  x="${x//"$p1"/$b}"
  MK_R="${x//"$p2"/$q}"
}

# Claude Code's folder name for a launch path: every non-alphanumeric becomes "-".
mk_slug() {
  printf '%s\n' "$1" | sed 's/[^A-Za-z0-9]/-/g'
}

# _mk_norm_into <path>: sets MK_R to the form used only for comparing paths: every "\" becomes "/",
# repeated "/" become one, "C:" becomes "/c", trailing "/" are dropped, and an empty result is "/".
# Pure shell (no subprocess): it runs once or more for every stamp on the device.
_mk_norm_into() {
  local p="$1" s=/ dd=// letter rest t up=ABCDEFGHIJKLMNOPQRSTUVWXYZ low=abcdefghijklmnopqrstuvwxyz
  p="${p//\\/$s}"
  while [[ $p == *//* ]]; do p="${p//$dd/$s}"; done
  if [[ "$p" =~ ^([A-Za-z]):(/.*)?$ ]]; then
    letter="${BASH_REMATCH[1]}"
    rest="${BASH_REMATCH[2]}"
    case "$up" in *"$letter"*) t="${up%%$letter*}"; letter="${low:${#t}:1}" ;; esac
    p="/$letter$rest"
  fi
  while [[ $p == */ ]]; do p="${p%/}"; done
  [ -n "$p" ] || p=/
  MK_R="$p"
}

# _mk_is_home_or_above <folder>: succeeds when the folder is the home folder or a folder above it, by the shared
# inside test (_mk_inside_into: the normalised strings, then -ef walking up from the home folder, so another
# spelling or a symlink is caught). Fails when the home folder cannot be found. The one test for "home or above".
_mk_is_home_or_above() {
  local home
  home=$(CDPATH= cd -- "$HOME" 2>/dev/null && pwd) || return 1
  [ -n "$home" ] || return 1
  _mk_inside_into "$1" "$home"
}

# _mk_refuse_home <root>: prints the refusal and succeeds when <root> is the home folder or above it.
_mk_refuse_home() {
  _mk_is_home_or_above "$1" || return 1
  echo "The home folder cannot be a memkit project. Use the project's own folder." >&2
  return 0
}

# A form used only for comparing paths (see _mk_norm_into).
mk_norm_path() {
  _mk_norm_into "$1"
  printf '%s\n' "$MK_R"
}

# _mk_rel_into <root> <path>: sets MK_R to "." if equal or the relative path if inside, and succeeds;
# fails if outside. Pure shell.
_mk_rel_into() {
  local r p prefix
  _mk_norm_into "$1"; r="$MK_R"
  _mk_norm_into "$2"; p="$MK_R"
  if [ "$r" = "$p" ]; then
    MK_R=.
    return 0
  fi
  prefix="$r/"
  [ "$r" = "/" ] && prefix="/"
  case "$p" in
    "$prefix"*) MK_R="${p#"$prefix"}"; return 0 ;;
  esac
  return 1
}

# mk_rel_path <root> <path>: "." if equal, relative path if inside, exit 1 if outside.
mk_rel_path() {
  _mk_rel_into "$1" "$2" || return 1
  printf '%s\n' "$MK_R"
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

# Relative paths of git repos at depth 1-2 under <root>; "." first if <root> is a git repo or is inside one
# (the project then sits in that repo's work tree, and its memkit files must be kept out of it).
mk_child_repos() {
  local root="${1%/}" a b
  if [ -e "$root/.git" ] || _mk_in_work_tree "$root"; then printf '.\n'; fi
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

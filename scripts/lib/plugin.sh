# Read-only helpers for the skills: the plugin's own files, one user setting, and the project root.
# Claude Code asks before a skill reads a file outside the project, so the skills read these through the script.

MK_PLUGIN_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd)"

# _mk_json_value <file> <key>: the value of the first "<key>": <value> in the file, or empty when the file or
# the key is absent. A best-effort read, not a JSON parser: it matches the key anywhere in the file (nested or
# not), and the key and its value must be on one line. A string value is printed without its quotes, with \\
# and \" undone; any other value up to the next comma, } or space. <key> must hold only letters.
_mk_json_value() {
  local m v
  [ -f "$1" ] || return 0
  m=$(grep -oE "\"$2\"[[:space:]]*:[[:space:]]*(\"([^\"\\\\]|\\\\.)*\"|[^,}[:space:]]+)" -- "$1" 2>/dev/null | head -n 1)
  [ -n "$m" ] || return 0
  v="${m#*:}"
  v="${v#"${v%%[![:space:]]*}"}"
  case "$v" in
    \"*\") v="${v#\"}"; _mk_json_unescape_into "${v%\"}"; v="$MK_R" ;;
  esac
  printf '%s\n' "$v"
}

# mk_show <name>: CLI "show". Prints a file that ships with the plugin, byte for byte.
mk_show() {
  local usage="usage: memkit.sh show <templates/map.md|templates/MEMORY-header.md|skills/<setup|export|import|review>/SKILL.md>"
  [ $# -eq 1 ] || { echo "$usage" >&2; return 2; }
  case "$1" in
    templates/map.md|templates/MEMORY-header.md|skills/setup/SKILL.md|skills/export/SKILL.md|skills/import/SKILL.md|skills/review/SKILL.md) ;;
    *) echo "$usage" >&2; return 2 ;;
  esac
  [ -f "$MK_PLUGIN_ROOT/$1" ] || { echo "memkit: plugin file not found: $MK_PLUGIN_ROOT/$1" >&2; return 1; }
  cat -- "$MK_PLUGIN_ROOT/$1"
}

# mk_user_setting <key>: CLI "user-setting". Prints <key>=<value> from settings.json in the Claude config
# folder; the value is empty when the file or the key is absent. Read-only; only the keys below.
mk_user_setting() {
  local usage="usage: memkit.sh user-setting <blockReadsOutsideWorkingDirectories|cleanupPeriodDays|autoMemoryDirectory>"
  [ $# -eq 1 ] || { echo "$usage" >&2; return 2; }
  case "$1" in
    blockReadsOutsideWorkingDirectories|cleanupPeriodDays|autoMemoryDirectory) ;;
    *) echo "$usage" >&2; return 2 ;;
  esac
  printf '%s=%s\n' "$1" "$(_mk_json_value "$(_mk_config_dir)/settings.json" "$1")"
}

# mk_find_root <start>: CLI "find-root". Prints root=<path>, start=<path>, source=pointer|start, start_in_root=yes|no
# (yes when the start folder is the root or inside it, by the shared inside test on the paths as given or on
# their physical paths) and root_is_home=yes|no (yes when the root is the home folder or a folder above it,
# by _mk_is_home_or_above), paths in the plain
# form `cd && pwd` gives (no trailing slash, no "." or ".." parts). When <start>/.claude/settings.local.json
# holds an autoMemoryDirectory that is absolute (a "~/" at the front means the home folder), ends in
# /.claude/memory and names an existing folder, the root is that folder's parent's parent (source=pointer),
# unless that is the home folder or a folder above it, or <start> itself is. Otherwise the root is <start>
# (source=start). So root_is_home=yes exactly when <start> is the home folder or above it. When the
# pointer's root is the start folder itself, <start>'s own spelling is printed, so the two compare equal.
# Same best-effort read as user-setting.
mk_find_root() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh find-root <start-folder>" >&2; return 2; }
  local start v base root sir proot pstart rih=no
  start=$(CDPATH= cd -- "$1" 2>/dev/null && pwd) || { echo "memkit: not a folder: $1" >&2; return 2; }
  # A session started in the home folder, or above it, is never a project's session: its pointer is not read.
  if _mk_is_home_or_above "$start"; then
    rih=yes
    v=""
  else
    v=$(_mk_json_value "$start/.claude/settings.local.json" autoMemoryDirectory)
  fi
  case "$v" in "~/"*) v="$HOME/${v#\~/}" ;; esac
  while [ "${#v}" -gt 1 ] && [[ $v == */ ]]; do v="${v%/}"; done
  base=""
  case "$v" in
    /*/.claude/memory|[A-Za-z]:[/\\]*/.claude/memory) base="${v%/.claude/memory}" ;;
    /*\\.claude\\memory|[A-Za-z]:[/\\]*\\.claude\\memory) base="${v%\\.claude\\memory}" ;;
  esac
  if [ -n "$base" ] && [ -d "$v" ] && root=$(CDPATH= cd -- "$base" 2>/dev/null && pwd); then
    # The home folder, or a folder above it, is never a project root taken from a pointer.
    if ! _mk_is_home_or_above "$root"; then
      [ "$root" -ef "$start" ] && root="$start"
      sir=no
      if _mk_inside_into "$root" "$start"; then
        sir=yes
      else
        # A start reached through a symlink to a folder inside the root: judge the two physical paths too.
        proot=$(CDPATH= cd -P -- "$root" 2>/dev/null && pwd -P)
        pstart=$(CDPATH= cd -P -- "$start" 2>/dev/null && pwd -P)
        [ -n "$proot" ] && [ -n "$pstart" ] && _mk_inside_into "$proot" "$pstart" && sir=yes
      fi
      printf 'root=%s\nstart=%s\nsource=pointer\nstart_in_root=%s\nroot_is_home=no\n' "$root" "$start" "$sir"
      return 0
    fi
  fi
  printf 'root=%s\nstart=%s\nsource=start\nstart_in_root=yes\nroot_is_home=%s\n' "$start" "$start" "$rih"
}

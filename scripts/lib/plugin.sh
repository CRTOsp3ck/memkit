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

# _mk_pointer_base_into <autoMemoryDirectory value>: for a value that is absolute (a "~/" at the front means
# the home folder; "/...", "C:/..." or "C:\...") and ends in /.claude/memory (or \.claude\memory), sets MK_V to
# the value with "~/" expanded and trailing "/" dropped, MK_R to the folder two levels up, and succeeds.
# Fails for any other value. Strings only: nothing is looked up on disk.
_mk_pointer_base_into() {
  local v="$1"
  case "$v" in "~/"*) v="$HOME/${v#\~/}" ;; esac
  while [ "${#v}" -gt 1 ] && [[ $v == */ ]]; do v="${v%/}"; done
  MK_V="$v"
  case "$v" in
    /*/.claude/memory|[A-Za-z]:[/\\]*/.claude/memory) MK_R="${v%/.claude/memory}"; return 0 ;;
    /*\\.claude\\memory|[A-Za-z]:[/\\]*\\.claude\\memory) MK_R="${v%\\.claude\\memory}"; return 0 ;;
  esac
  return 1
}

# _mk_native_into <folder>: sets MK_R to an existing folder's full path in the form the operating system's own
# programs use: `pwd -W` (Git Bash) or `cygpath -m` gives "C:/Users/me/proj" where they work; elsewhere
# (macOS, Linux) the path is unchanged.
_mk_native_into() {
  local w
  if w=$(CDPATH= cd -- "$1" 2>/dev/null && pwd -W 2>/dev/null) && [ -n "$w" ]; then
    MK_R="$w"
  elif command -v cygpath >/dev/null 2>&1 && w=$(cygpath -m -- "$1" 2>/dev/null) && [ -n "$w" ]; then
    MK_R="$w"
  else
    MK_R="$1"
  fi
}

# _mk_print_root <root> <start> <source> <start_in_root> <root_is_home>: find-root's six lines. The last,
# memory_setting, is <root>/.claude/memory in the system's own form (_mk_native_into): the value the skills
# write as autoMemoryDirectory.
_mk_print_root() {
  _mk_native_into "$1"
  printf 'root=%s\nstart=%s\nsource=%s\nstart_in_root=%s\nroot_is_home=%s\nmemory_setting=%s\n' \
    "$1" "$2" "$3" "$4" "$5" "$MK_R/.claude/memory"
}

# mk_find_root <start> [--named]: CLI "find-root". Prints six lines: root=<path>, start=<path>,
# source=pointer|start, start_in_root=yes|no (yes when the start folder is the root or inside it, by the shared
# inside test on the paths as given or on their physical paths), root_is_home=yes|no (yes when the root is the
# home folder or a folder above it, by _mk_is_home_or_above) and memory_setting=<path> (see _mk_print_root).
# Paths are in the plain form `cd && pwd` gives (no trailing slash, no "." or ".." parts). When
# <start>/.claude/settings.local.json holds an autoMemoryDirectory that _mk_pointer_base_into takes and that
# names an existing folder, the root is that folder's parent's parent (source=pointer), unless that is the home
# folder or a folder above it, or <start> itself is. Otherwise the root is <start> (source=start). So
# root_is_home=yes exactly when <start> is the home folder or above it. When the pointer's root is the start
# folder itself, <start>'s own spelling is printed, so the two compare equal. With --named the folder is the
# root as named (a folder the user named): the pointer is not read. Same best-effort read as user-setting.
mk_find_root() {
  local usage="usage: memkit.sh find-root <start-folder> [--named]"
  [ $# -eq 1 ] || { [ $# -eq 2 ] && [ "$2" = --named ]; } || { echo "$usage" >&2; return 2; }
  local start v="" base root sir proot pstart rih=no
  start=$(CDPATH= cd -- "$1" 2>/dev/null && pwd) || { echo "memkit: not a folder: $1" >&2; return 2; }
  # A session started in the home folder, or above it, is never a project's session: its pointer is not read.
  if _mk_is_home_or_above "$start"; then
    rih=yes
  elif [ $# -eq 1 ]; then
    v=$(_mk_json_value "$start/.claude/settings.local.json" autoMemoryDirectory)
  fi
  if _mk_pointer_base_into "$v"; then
    base="$MK_R" v="$MK_V"
    if [ -d "$v" ] && root=$(CDPATH= cd -- "$base" 2>/dev/null && pwd) &&
      ! _mk_is_home_or_above "$root"; then
      # (The home folder, or a folder above it, is never a project root taken from a pointer.)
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
      _mk_print_root "$root" "$start" pointer "$sir" no
      return 0
    fi
  fi
  _mk_print_root "$start" "$start" start yes "$rih"
}

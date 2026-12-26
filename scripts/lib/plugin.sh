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

# mk_find_root <start>: CLI "find-root". Prints root=<path> and source=pointer|start. When
# <start>/.claude/settings.local.json holds an autoMemoryDirectory that ends in /.claude/memory (a "~/" at the
# front means the home folder) and that folder exists, the root is that value without /.claude/memory
# (source=pointer); otherwise the root is <start> (source=start). Same best-effort read as user-setting.
mk_find_root() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh find-root <start-folder>" >&2; return 2; }
  local start v
  start=$(mk_abs_path "$1")
  while [ "${#start}" -gt 1 ] && [[ $start == */ ]]; do start="${start%/}"; done
  [ -d "$start" ] || { echo "memkit: not a folder: $start" >&2; return 2; }
  v=$(_mk_json_value "$start/.claude/settings.local.json" autoMemoryDirectory)
  case "$v" in "~/"*) v="$HOME/${v#\~/}" ;; esac
  while [ "${#v}" -gt 1 ] && [[ $v == */ ]]; do v="${v%/}"; done
  if [ -d "$v" ]; then
    case "$v" in
      ?*/.claude/memory) printf 'root=%s\nsource=pointer\n' "${v%/.claude/memory}"; return 0 ;;
      ?*\\.claude\\memory) printf 'root=%s\nsource=pointer\n' "${v%\\.claude\\memory}"; return 0 ;;
    esac
  fi
  printf 'root=%s\nsource=start\n' "$start"
}

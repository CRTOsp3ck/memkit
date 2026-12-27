# Per-device record: <root>/.claude/memkit.local, tab-separated lines.
#   id<TAB><project-id>
#   chats<TAB><group><TAB><hidden-folder><TAB>imported   (written by import for each folder it put chats in;
#     only lines with mode "imported" are read; any other chats line is ignored: see discover.sh)
#   imported-chat<TAB><session-id>   (written by import for each chat it wrote into a chat folder; export
#     treats that chat as the project's own whatever its stamps say)
#   sorted<TAB><hidden-folder><TAB><memory-file-name>   (a line without the file name is ignored)
#   reviewed<TAB><memory-file-name><TAB><YYYY-MM-DD>     (one line per file name; the latest date counts)

MK_TAB=$'\t'

mk_record_file() {
  printf '%s\n' "${1%/}/.claude/memkit.local"
}

# mk_record_add <root> <kind> <field> [field]: appends the line unless already there.
mk_record_add() {
  [ $# -ge 3 ] || { echo "usage: memkit.sh record-add <root> <kind> <field> [field]" >&2; return 2; }
  local root="$1" kind="$2" line f file
  shift 2
  line="$kind"
  for f in "$@"; do
    line="$line$MK_TAB$f"
  done
  file=$(mk_record_file "$root")
  if [ ! -d "${root%/}" ] || ! mkdir -p "${root%/}/.claude" 2>/dev/null; then
    echo "memkit: cannot write the record for $root (no .claude folder); skipped" >&2
    return 0
  fi
  if [ -f "$file" ] && grep -Fxq -- "$line" "$file"; then
    return 0
  fi
  printf '%s\n' "$line" >> "$file"
}

# mk_record_list <root> <kind>: fields of every line of that kind (tab-separated).
mk_record_list() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh record-list <root> <kind>" >&2; return 2; }
  local file
  file=$(mk_record_file "$1")
  [ -f "$file" ] || return 0
  grep -- "^$2$MK_TAB" "$file" | sed "s/^[^$MK_TAB]*$MK_TAB//"
  return 0
}

# mk_project_id <root>: memory folder id, else the record's id, else a new one.
mk_project_id() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh project-id <root>" >&2; return 2; }
  local root="${1%/}" idfile id file tmp
  idfile="$root/.claude/memory/.memkit-id"
  file=$(mk_record_file "$root")
  if [ -f "$idfile" ]; then
    id=$(head -n 1 "$idfile")
  fi
  [ -n "$id" ] || id=$(mk_record_list "$root" id | head -n 1)
  [ -n "$id" ] || id="mk-$(date +%s)-$RANDOM$RANDOM"

  if [ -d "$root/.claude/memory" ] && [ ! -f "$idfile" ]; then
    printf '%s\n' "$id" > "$idfile"
  fi
  if [ ! -d "$root" ]; then
    echo "memkit: $root does not exist; project id not recorded" >&2
  elif [ "$(mk_record_list "$root" id)" != "$id" ] && mkdir -p "$root/.claude" 2>/dev/null; then
    tmp="$file.tmp.$$"
    { { [ ! -f "$file" ] || grep -v -- "^id$MK_TAB" "$file" || [ $? -eq 1 ]; } &&
      printf 'id%s%s\n' "$MK_TAB" "$id"; } > "$tmp" 2>/dev/null &&
      mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; echo "memkit: could not write $file" >&2; return 1; }
  fi
  printf '%s\n' "$id"
}

# mk_mark_reviewed <root> <file-name>... [today=YYYY-MM-DD]: CLI "mark-reviewed". Records today's date
# (or the given one) as the day each named memory was last reviewed on this device, replacing its older line.
mk_mark_reviewed() {
  local usage="usage: memkit.sh mark-reviewed <root> <file-name>... [today=YYYY-MM-DD]"
  [ $# -ge 2 ] || { echo "$usage" >&2; return 2; }
  local root today n file tmp last
  root=$(mk_abs_path "${1%/}")
  shift
  [ -d "$root" ] || { echo "memkit: not a folder: $root" >&2; return 2; }
  today=$(date +%Y-%m-%d)
  last="${!#}"
  case "$last" in
    today=*)
      today="${last#today=}"
      case "$today" in
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
        *) echo "memkit: not a date (YYYY-MM-DD): $today" >&2; return 2 ;;
      esac
      set -- "${@:1:$(($# - 1))}" ;;
  esac
  [ $# -ge 1 ] || { echo "$usage" >&2; return 2; }
  for n in "$@"; do
    case "$n" in
      ""|*/*|*"$MK_TAB"*) echo "memkit: not a plain file name: $n" >&2; return 2 ;;
    esac
  done
  mkdir -p -- "$root/.claude" || { echo "memkit: could not make $root/.claude" >&2; return 1; }
  file=$(mk_record_file "$root")
  for n in "$@"; do
    [ -f "$file" ] && grep -Fxq -- "reviewed$MK_TAB$n$MK_TAB$today" "$file" && continue
    if [ -f "$file" ] && grep -q -- "^reviewed$MK_TAB" "$file"; then
      tmp="$file.tmp.$$"
      PREFIX="reviewed$MK_TAB$n$MK_TAB" awk 'index($0, ENVIRON["PREFIX"]) != 1' "$file" > "$tmp" &&
        mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; echo "memkit: could not write $file" >&2; return 1; }
    fi
    mk_record_add "$root" reviewed "$n" "$today" || return 1
  done
}

# mk_mark_sorted <root> <hidden-folder> [file-name ...]: CLI "mark-sorted". Records each named memory
# file of that hidden folder as sorted; with no names, every memory file now in the folder.
mk_mark_sorted() {
  [ $# -ge 2 ] || { echo "usage: memkit.sh mark-sorted <root> <hidden-folder> [file-name ...]" >&2; return 2; }
  local root folder="$2" n
  root=$(mk_abs_path "$1")
  shift 2
  for n in "$@"; do
    case "$n" in
      ""|*/*|*"$MK_TAB"*) echo "memkit: not a plain file name: $n" >&2; return 2 ;;
    esac
  done
  if [ $# -eq 0 ]; then
    while IFS= read -r n; do
      [ -n "$n" ] || continue
      mk_record_add "$root" sorted "$folder" "$n" || return 1
    done <<EOF2
$(_mk_hm_files "$(mk_projects_dir)/$folder")
EOF2
    return 0
  fi
  for n in "$@"; do
    mk_record_add "$root" sorted "$folder" "$n" || return 1
  done
}

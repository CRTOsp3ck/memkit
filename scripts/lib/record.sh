# Per-device record: <root>/.claude/memkit.local, tab-separated lines.
#   id<TAB><project-id>
#   chats<TAB><group><TAB><hidden-folder>
#   sorted<TAB><hidden-folder>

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
    { [ -f "$file" ] && grep -v -- "^id$MK_TAB" "$file"; printf 'id%s%s\n' "$MK_TAB" "$id"; } > "$tmp"
    mv "$tmp" "$file"
  fi
  printf '%s\n' "$id"
}

# mk_mark_sorted <root> <hidden-folder>: CLI "mark-sorted".
mk_mark_sorted() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh mark-sorted <root> <hidden-folder>" >&2; return 2; }
  mk_record_add "$1" sorted "$2"
}

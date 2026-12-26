# Decides which hidden chat folders belong to a project.

# mk_stamps <folder-path>: distinct cwd stamps of the chats in a hidden folder.
mk_stamps() {
  local f found=0
  for f in "$1"/*.jsonl; do
    [ -f "$f" ] && found=1
  done
  [ "$found" -eq 1 ] || return 0
  grep -oh '"cwd":"[^"]*"' "$1"/*.jsonl 2>/dev/null |
    sed -e 's/^"cwd":"//' -e 's/"$//' -e 's/\\\\/\\/g' | sort -u
  return 0
}

# mk_discover_chats <root>: rows of "group<TAB>hidden-folder".
mk_discover_chats() {
  local root="$1" proj d name stamp rel best bestlen group seen="" group_rec folder
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)

  while IFS="$MK_TAB" read -r group_rec folder; do
    [ -n "$folder" ] || continue
    [ -d "$proj/$folder" ] || continue
    case "$seen" in *"$MK_TAB$folder$MK_TAB"*) continue ;; esac
    seen="$seen$MK_TAB$folder$MK_TAB"
    printf '%s\t%s\n' "$group_rec" "$folder"
  done <<EOF2
$(mk_record_list "$root" chats)
EOF2

  for d in "$proj"/*/; do
    [ -d "$d" ] || continue
    name="${d%/}"
    name="${name##*/}"
    case "$seen" in *"$MK_TAB$name$MK_TAB"*) continue ;; esac
    best=""
    bestlen=0
    group=""
    while IFS= read -r stamp; do
      [ -n "$stamp" ] || continue
      rel=$(mk_rel_path "$root" "$stamp") || continue
      if [ "$(mk_slug "$stamp")" = "$name" ]; then
        group="$rel"
      fi
      if [ -z "$best" ] || [ "${#rel}" -lt "$bestlen" ]; then
        best="$rel"
        bestlen="${#rel}"
      fi
    done <<EOF2
$(mk_stamps "${d%/}")
EOF2
    [ -n "$best" ] || continue
    [ -n "$group" ] || group="$best"
    seen="$seen$MK_TAB$name$MK_TAB"
    mk_record_add "$root" chats "$group" "$name"
    printf '%s\t%s\n' "$group" "$name"
  done
  return 0
}

# CLI "discover".
mk_discover() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh discover <root>" >&2; return 2; }
  mk_discover_chats "$1"
}

# _mk_hm_files <hidden-folder-path>: memory file names directly in its memory/ folder, MEMORY.md left out.
_mk_hm_files() {
  local f n
  [ -d "$1/memory" ] || return 0
  for f in "$1"/memory/*.md; do
    [ -f "$f" ] || continue
    n="${f##*/}"
    [ "$n" = MEMORY.md ] && continue
    printf '%s\n' "$n"
  done
  return 0
}

# mk_hidden_memory_todo <root> <hidden-folder>: memory file names in that folder not yet recorded as sorted.
mk_hidden_memory_todo() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh hidden-memory-todo <root> <hidden-folder>" >&2; return 2; }
  local root sorted n
  root=$(mk_abs_path "$1")
  sorted=$(mk_record_list "$root" sorted)
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    printf '%s\n' "$sorted" | grep -Fxq -- "$2$MK_TAB$n" || printf '%s\n' "$n"
  done <<EOF2
$(_mk_hm_files "$(mk_projects_dir)/$2")
EOF2
  return 0
}

# mk_hidden_memory <root>: "todo<TAB>hidden-folder<TAB>files-not-yet-sorted" or "done<TAB>hidden-folder<TAB>all-files".
mk_hidden_memory() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh hidden-memory <root>" >&2; return 2; }
  local root="$1" proj group folder total n
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)
  while IFS="$MK_TAB" read -r group folder; do
    [ -n "$folder" ] || continue
    total=$(_mk_hm_files "$proj/$folder" | wc -l | tr -d ' ')
    [ "$total" -gt 0 ] || continue
    n=$(mk_hidden_memory_todo "$root" "$folder" | wc -l | tr -d ' ')
    if [ "$n" -gt 0 ]; then
      printf 'todo\t%s\t%s\n' "$folder" "$n"
    else
      printf 'done\t%s\t%s\n' "$folder" "$total"
    fi
  done <<EOF2
$(mk_discover_chats "$root")
EOF2
  return 0
}

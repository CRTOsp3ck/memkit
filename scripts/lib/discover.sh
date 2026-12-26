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

# mk_hidden_memory <root>: "todo|done<TAB>hidden-folder<TAB>count".
mk_hidden_memory() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh hidden-memory <root>" >&2; return 2; }
  local root="$1" proj group folder n state
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)
  while IFS="$MK_TAB" read -r group folder; do
    [ -n "$folder" ] || continue
    [ -d "$proj/$folder/memory" ] || continue
    n=$(find "$proj/$folder/memory" -type f -name '*.md' | wc -l | tr -d ' ')
    [ "$n" -gt 0 ] || continue
    state=todo
    mk_record_list "$root" sorted | grep -Fxq -- "$folder" && state=done
    printf '%s\t%s\t%s\n' "$state" "$folder" "$n"
  done <<EOF2
$(mk_discover_chats "$root")
EOF2
  return 0
}

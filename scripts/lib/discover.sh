# Decides which hidden chat folders belong to a project.
# A folder is "all" when its name is the slug of a path inside the root (its sessions were started
# inside the project; every chat in it belongs), or when the user named it with --extra.
# It is "part" when some chat in it has a stamp inside the root but its name is not the slug of any
# such path (its sessions were started elsewhere); only the chats with a stamp inside the root belong.
# Two start folders can share one hidden folder name (ws/b inside the root, ws-b outside it). In an "all"
# folder, a chat whose first stamp is outside the root but has the folder's name is a "look-alike": it was
# started outside the project and is handled like a chat in a "part" folder.

# _mk_has_chats <folder-path>: succeeds when the folder holds at least one <id>.jsonl file.
_mk_has_chats() {
  local f
  for f in "$1"/*.jsonl; do
    [ -f "$f" ] && return 0
  done
  return 1
}

# A path stamp as written in a chat file.
MK_CWD_PAT='"cwd":"[^"]*"'

# _mk_raw_stamps <folder-path>: distinct "cwd":"..." fields of its chats, exactly as written.
_mk_raw_stamps() {
  _mk_has_chats "$1" || return 0
  grep -oh "$MK_CWD_PAT" "$1"/*.jsonl 2>/dev/null | sort -u
  return 0
}

# _mk_stamp_path: reads raw "cwd":"..." fields on stdin and prints their paths, JSON escapes undone.
_mk_stamp_path() {
  sed -e 's/^"cwd":"//' -e 's/"$//' -e 's/\\\\/\\/g'
}

# mk_stamps <folder-path>: distinct cwd stamps of the chats in a hidden folder.
mk_stamps() {
  _mk_raw_stamps "$1" | _mk_stamp_path | sort -u
  return 0
}

# _mk_inside_chats <root> <folder-path>: the chat files in the folder that carry a stamp that is the root
# or inside it, one path per line. Each distinct stamp is read and judged as mk_stamps and mk_rel_path do.
_mk_inside_chats() {
  local raw n=0
  local -a pats
  while IFS= read -r raw; do
    [ -n "$raw" ] || continue
    if mk_rel_path "$1" "$(printf '%s\n' "$raw" | _mk_stamp_path)" >/dev/null; then
      pats[n]="-e"
      pats[n + 1]="$raw"
      n=$((n + 2))
    fi
  done <<EOF2
$(_mk_raw_stamps "$2")
EOF2
  [ "$n" -gt 0 ] || return 0
  grep -l -F "${pats[@]}" -- "$2"/*.jsonl 2>/dev/null
  return 0
}

# _mk_count_inside <root> <folder-path>: how many chat files in the folder carry a stamp inside the root.
_mk_count_inside() {
  _mk_inside_chats "$1" "$2" | grep -c . | tr -d ' '
}

# _mk_first_raw_stamp <chat-file>: its first "cwd":"..." field in file order (the folder the session was
# started in), exactly as written; nothing if it has none.
_mk_first_raw_stamp() {
  grep -m 1 -o "$MK_CWD_PAT" -- "$1" 2>/dev/null | head -n 1
  return 0
}

# _mk_stamp_lookalike <root> <folder-name> <raw-stamp>: succeeds when the stamp's path is outside the root
# but has this hidden folder's name: a different local folder whose sessions share the hidden folder.
_mk_stamp_lookalike() {
  local p
  [ -n "$3" ] || return 1
  p=$(printf '%s\n' "$3" | _mk_stamp_path)
  mk_rel_path "$1" "$p" >/dev/null && return 1
  [ "$(mk_slug "$p")" = "$2" ]
}

# _mk_lookalike_chats <root> <folder-path>: the chat files in the folder whose first stamp is a look-alike
# (see _mk_stamp_lookalike), one path per line. They were started outside the project.
_mk_lookalike_chats() {
  local raw name f n=0
  local -a pats
  name="${2##*/}"
  while IFS= read -r raw; do
    [ -n "$raw" ] || continue
    if _mk_stamp_lookalike "$1" "$name" "$raw"; then
      pats[n]="-e"
      pats[n + 1]="$raw"
      n=$((n + 2))
    fi
  done <<EOF2
$(_mk_raw_stamps "$2")
EOF2
  [ "$n" -gt 0 ] || return 0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    _mk_stamp_lookalike "$1" "$name" "$(_mk_first_raw_stamp "$f")" && printf '%s\n' "$f"
  done <<EOF2
$(grep -l -F "${pats[@]}" -- "$2"/*.jsonl 2>/dev/null)
EOF2
  return 0
}

# _mk_lookalike_inside <root> <folder-path>: the look-alike chat files that also carry a stamp inside the root.
_mk_lookalike_inside() {
  local look inside f
  look=$(_mk_lookalike_chats "$1" "$2")
  [ -n "$look" ] || return 0
  inside=$(_mk_inside_chats "$1" "$2")
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    printf '%s\n' "$inside" | grep -Fxq -- "$f" && printf '%s\n' "$f"
  done <<EOF2
$look
EOF2
  return 0
}

# _mk_folder_judge <root> <folder-path>: "group<TAB>all|part" for a folder with a stamp inside the root;
# nothing for one without.
_mk_folder_judge() {
  local root="$1" d="$2" name stamp rel best="" bestlen=0 group=""
  name="${d##*/}"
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
$(mk_stamps "$d")
EOF2
  [ -n "$best" ] || return 0
  if [ -n "$group" ]; then
    printf '%s\tall\n' "$group"
  else
    printf '%s\tpart\n' "$best"
  fi
}

# mk_discover_chats <root>: rows of "group<TAB>hidden-folder<TAB>all|part".
# Record lines without a mode (chats<TAB>group<TAB>folder) are "all" unless the folder's stamps say "part".
mk_discover_chats() {
  local root="$1" proj d name seen="" group_rec folder mode judged
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)

  while IFS="$MK_TAB" read -r group_rec folder mode; do
    [ -n "$folder" ] || continue
    [ -d "$proj/$folder" ] || continue
    case "$seen" in *"$MK_TAB$folder$MK_TAB"*) continue ;; esac
    seen="$seen$MK_TAB$folder$MK_TAB"
    case "$mode" in
      all|part) ;;
      *)
        judged=$(_mk_folder_judge "$root" "$proj/$folder")
        mode=all
        [ "${judged##*"$MK_TAB"}" = part ] && mode=part ;;
    esac
    printf '%s\t%s\t%s\n' "$group_rec" "$folder" "$mode"
  done <<EOF2
$(mk_record_list "$root" chats)
EOF2

  for d in "$proj"/*/; do
    [ -d "$d" ] || continue
    name="${d%/}"
    name="${name##*/}"
    case "$seen" in *"$MK_TAB$name$MK_TAB"*) continue ;; esac
    judged=$(_mk_folder_judge "$root" "${d%/}")
    [ -n "$judged" ] || continue
    mode="${judged##*"$MK_TAB"}"
    group_rec="${judged%"$MK_TAB"*}"
    seen="$seen$MK_TAB$name$MK_TAB"
    mk_record_add "$root" chats "$group_rec" "$name" "$mode"
    printf '%s\t%s\t%s\n' "$group_rec" "$name" "$mode"
  done
  return 0
}

# CLI "discover".
mk_discover() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh discover <root>" >&2; return 2; }
  mk_discover_chats "$1"
}

# mk_outside_chats <root>: CLI "outside-chats". "hidden-folder<TAB>n" per folder, where n is the number of
# chats started outside the project that carry a stamp inside the root: in a "part" folder, every chat with
# such a stamp; in an "all" folder, the look-alikes with such a stamp. Folders with none are left out.
mk_outside_chats() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh outside-chats <root>" >&2; return 2; }
  local root proj group folder mode n
  root=$(mk_abs_path "$1")
  proj=$(mk_projects_dir)
  while IFS="$MK_TAB" read -r group folder mode; do
    [ -n "$folder" ] || continue
    if [ "$mode" = part ]; then
      n=$(_mk_count_inside "$root" "$proj/$folder")
    else
      n=$(_mk_lookalike_inside "$root" "$proj/$folder" | grep -c . | tr -d ' ')
    fi
    [ "$n" -gt 0 ] && printf '%s\t%s\n' "$folder" "$n"
  done <<EOF2
$(mk_discover_chats "$root")
EOF2
  return 0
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

# _mk_hm_todo <root> <hidden-folder>: memory file names in that folder not yet recorded as sorted.
_mk_hm_todo() {
  local sorted n
  sorted=$(mk_record_list "$1" sorted)
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    printf '%s\n' "$sorted" | grep -Fxq -- "$2$MK_TAB$n" || printf '%s\n' "$n"
  done <<EOF2
$(_mk_hm_files "$(mk_projects_dir)/$2")
EOF2
  return 0
}

# mk_hidden_memory_todo <root> <hidden-folder>: memory file names in that folder not yet recorded as sorted.
# Prints nothing unless discovery lists the folder as "all": a "part" folder's memories are never offered.
mk_hidden_memory_todo() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh hidden-memory-todo <root> <hidden-folder>" >&2; return 2; }
  local root group folder mode ok=0
  root=$(mk_abs_path "$1")
  while IFS="$MK_TAB" read -r group folder mode; do
    [ "$folder" = "$2" ] && [ "$mode" = all ] && ok=1
  done <<EOF2
$(mk_discover_chats "$root")
EOF2
  [ "$ok" -eq 1 ] || return 0
  _mk_hm_todo "$root" "$2"
}

# mk_hidden_memory <root>: "todo<TAB>hidden-folder<TAB>files-not-yet-sorted" or "done<TAB>hidden-folder<TAB>all-files".
# Only "all" folders are looked at.
mk_hidden_memory() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh hidden-memory <root>" >&2; return 2; }
  local root="$1" proj group folder mode total n
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)
  while IFS="$MK_TAB" read -r group folder mode; do
    [ -n "$folder" ] || continue
    [ "$mode" = all ] || continue
    total=$(_mk_hm_files "$proj/$folder" | wc -l | tr -d ' ')
    [ "$total" -gt 0 ] || continue
    n=$(_mk_hm_todo "$root" "$folder" | wc -l | tr -d ' ')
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

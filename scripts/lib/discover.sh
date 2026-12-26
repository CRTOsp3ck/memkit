# Decides which hidden chat folders and which chat files belong to a project.
#
# Claude Code keeps one hidden folder per folder a session was started in. Each chat file carries a "cwd"
# stamp for every folder its session worked in; its first stamp is the folder it was started in.
#
# Folders (for a root):
#   all   some chat in it was started inside the root (its first stamp is inside), or import recorded it
#         (record mode "imported"), or the user names it with --extra. The folder's name is not used.
#   part  no such evidence, but some chat in it carries a stamp inside the root.
#   (no row) anything else.
# Files in an "all" folder (named N), unless the user named the folder with --extra:
#   own      written here by import (record "imported-chat", whatever its stamps); first stamp inside the
#            root; or outside it with a slug other than N (imported, or continued here); or no stamp, when
#            the folder holds no look-alike.
# "Inside the root" is always decided by _mk_inside_rel (the strings, then the file system).
#   outside  a look-alike (first stamp outside the root, slug equal to N without letter case: started in
#            another folder that shares this folder name) that carries a stamp inside the root.
#   foreign  a look-alike with no stamp inside the root; or no stamp, when the folder holds a look-alike.
# Files in a "part" folder: "outside" if they carry a stamp inside the root; nothing else counts.

MK_NL=$'\n'

# A path stamp as written in a chat file.
MK_CWD_PAT='"cwd":"[^"]*"'

# _mk_has_chats <folder-path>: succeeds when the folder holds at least one <id>.jsonl file.
_mk_has_chats() {
  local f
  for f in "$1"/*.jsonl; do
    [ -f "$f" ] && return 0
  done
  return 1
}

# _mk_raw_stamps <folder-path>: distinct "cwd":"..." fields of its chats, exactly as written.
_mk_raw_stamps() {
  _mk_has_chats "$1" || return 0
  grep -oh "$MK_CWD_PAT" "$1"/*.jsonl 2>/dev/null | sort -u
  return 0
}

# _mk_first_stamps <chat-file>...: "chat-file<TAB>first cwd field" for each file that has a stamp,
# the first in file order (the folder its session was started in), exactly as written.
_mk_first_stamps() {
  LC_ALL=C awk -v pat="$MK_CWD_PAT" '
    FNR == 1 { done = 0 }
    !done && match($0, pat) { print FILENAME "\t" substr($0, RSTART, RLENGTH); done = 1; nextfile }
  ' "$@" 2>/dev/null
  return 0
}

# _mk_stamp_path: reads raw "cwd":"..." fields on stdin and prints their paths, JSON escapes undone.
_mk_stamp_path() {
  sed -e 's/^"cwd":"//' -e 's/"$//' -e 's/\\\\/\\/g'
}

# _mk_inside_rel <root> <path>: the one test for "inside the root". Prints the path relative to the root
# ("." for the root itself) and succeeds when the path is the root or inside it; fails otherwise.
# First by the strings (mk_rel_path). Then, when the path's folder exists on this device, by the file
# system: walking up from it, a folder that is the same folder as the root ([ -ef ]) makes it inside, with
# the part walked as its relative path. That catches another letter case on a file system that ignores
# case, and a root reached through a symlink. A folder that does not exist is judged by the strings alone.
_mk_inside_rel() {
  local d rel=""
  mk_rel_path "$1" "$2" && return 0
  [ -d "$1" ] || return 1
  d=$(mk_norm_path "$2")
  while [ -d "$d" ]; do
    if [ "$d" -ef "$1" ]; then
      printf '%s\n' "${rel:-.}"
      return 0
    fi
    [ "$d" != / ] || return 1
    rel="${d##*/}${rel:+/$rel}"
    d="${d%/*}"
    [ -n "$d" ] || d=/
  done
  return 1
}

# _mk_judge_stamps <root> [folder-name]: reads raw stamps on stdin and prints "in|look|other<TAB>raw".
# in: the root or inside it. look: outside it, and its slug equals the folder name without letter case
# (only when a name is given). other: anything else.
_mk_judge_stamps() {
  local raw p lname=""
  [ -z "$2" ] || lname=$(printf '%s\n' "$2" | tr 'A-Z' 'a-z')
  while IFS= read -r raw; do
    [ -n "$raw" ] || continue
    p=$(printf '%s\n' "$raw" | _mk_stamp_path)
    if _mk_inside_rel "$1" "$p" >/dev/null; then
      printf 'in\t%s\n' "$raw"
    elif [ -n "$lname" ] && [ "$(mk_slug "$p" | tr 'A-Z' 'a-z')" = "$lname" ]; then
      printf 'look\t%s\n' "$raw"
    else
      printf 'other\t%s\n' "$raw"
    fi
  done
}

# _mk_started_in <root> <chat-file>: succeeds when the chat's first stamp is the root itself.
_mk_started_in() {
  local first
  first=$(_mk_first_stamps "$2" | cut -f 2-)
  [ -n "$first" ] || return 1
  [ "$(_mk_inside_rel "$1" "$(printf '%s\n' "$first" | _mk_stamp_path)")" = "." ]
}

# _mk_inside_chats <root> <folder-path>: the chat files in the folder that carry a stamp that is the root
# or inside it, one path per line.
_mk_inside_chats() {
  local j raw n=0
  local -a pats
  while IFS="$MK_TAB" read -r j raw; do
    [ "$j" = in ] || continue
    pats[n]="-e"
    pats[n + 1]="$raw"
    n=$((n + 2))
  done <<EOF2
$(_mk_raw_stamps "$2" | _mk_judge_stamps "$1")
EOF2
  [ "$n" -gt 0 ] || return 0
  grep -l -F "${pats[@]}" -- "$2"/*.jsonl 2>/dev/null
  return 0
}

# _mk_folder_judge <root> <folder-path>: "group<TAB>all|part" from the folder's stamps, or nothing.
# The group is the path, relative to the root, of the stamp whose slug is the folder's name, else the
# shortest one inside the root.
_mk_folder_judge() {
  local root="$1" d="$2" name j raw p rel best="" bestlen=0 group="" ins="" f mode=part
  name="${d##*/}"
  while IFS="$MK_TAB" read -r j raw; do
    [ "$j" = in ] || continue
    ins="$ins$raw$MK_NL"
    p=$(printf '%s\n' "$raw" | _mk_stamp_path)
    rel=$(_mk_inside_rel "$root" "$p")
    if [ "$(mk_slug "$p")" = "$name" ]; then
      group="$rel"
    fi
    if [ -z "$best" ] || [ "${#rel}" -lt "$bestlen" ]; then
      best="$rel"
      bestlen="${#rel}"
    fi
  done <<EOF2
$(_mk_raw_stamps "$d" | _mk_judge_stamps "$root")
EOF2
  [ -n "$best" ] || return 0
  [ -n "$group" ] || group="$best"
  while IFS="$MK_TAB" read -r f raw; do
    case "$MK_NL$ins" in *"$MK_NL$raw$MK_NL"*) mode=all; break ;; esac
  done <<EOF2
$(_mk_first_stamps "$d"/*.jsonl)
EOF2
  printf '%s\t%s\n' "$group" "$mode"
}

# _mk_folder_files <root> <folder-path> <all|part>: "own|outside|foreign<TAB>chat-file" lines, as set out
# at the top of this file. In a "part" folder only "outside" lines are printed.
_mk_folder_files() {
  local root="$1" d="$2" j raw looks="" inside firsts f id imported stamped="" has_look=0 out=""
  _mk_has_chats "$d" || return 0
  if [ "$3" = part ]; then
    while IFS= read -r f; do
      [ -n "$f" ] && printf 'outside\t%s\n' "$f"
    done <<EOF2
$(_mk_inside_chats "$root" "$d")
EOF2
    return 0
  fi
  while IFS="$MK_TAB" read -r j raw; do
    [ "$j" = look ] && looks="$looks$raw$MK_NL"
  done <<EOF2
$(_mk_raw_stamps "$d" | _mk_judge_stamps "$root" "${d##*/}")
EOF2
  if [ -z "$looks" ]; then
    # No stamp in the folder is a look-alike, so no chat in it can be one.
    for f in "$d"/*.jsonl; do
      [ -f "$f" ] && printf 'own\t%s\n' "$f"
    done
    return 0
  fi
  # Chats that import wrote here are the project's own, whatever their stamps say.
  imported="$MK_NL$(mk_record_list "$root" imported-chat)$MK_NL"
  inside="$MK_NL$(_mk_inside_chats "$root" "$d")$MK_NL"
  firsts=$(_mk_first_stamps "$d"/*.jsonl)
  while IFS="$MK_TAB" read -r f raw; do
    [ -n "$f" ] || continue
    stamped="$stamped$f$MK_NL"
    id="${f##*/}"
    case "$imported" in *"$MK_NL${id%.jsonl}$MK_NL"*) out="${out}own$MK_TAB$f$MK_NL"; continue ;; esac
    case "$MK_NL$looks" in
      *"$MK_NL$raw$MK_NL"*)
        has_look=1
        case "$inside" in
          *"$MK_NL$f$MK_NL"*) out="${out}outside$MK_TAB$f$MK_NL" ;;
          *) out="${out}foreign$MK_TAB$f$MK_NL" ;;
        esac ;;
      *) out="${out}own$MK_TAB$f$MK_NL" ;;
    esac
  done <<EOF2
$firsts
EOF2
  for f in "$d"/*.jsonl; do
    [ -f "$f" ] || continue
    case "$MK_NL$stamped" in *"$MK_NL$f$MK_NL"*) continue ;; esac
    id="${f##*/}"
    case "$imported" in *"$MK_NL${id%.jsonl}$MK_NL"*) out="${out}own$MK_TAB$f$MK_NL"; continue ;; esac
    # No stamp: nobody can tell whose it is if the folder holds a look-alike.
    if [ "$has_look" -eq 1 ]; then
      out="${out}foreign$MK_TAB$f$MK_NL"
    else
      out="${out}own$MK_TAB$f$MK_NL"
    fi
  done
  printf '%s' "$out"
}

# mk_discover_chats <root>: rows of "group<TAB>hidden-folder<TAB>all|part".
# Only record lines written by import (mode "imported") count; every other folder is judged from its stamps.
mk_discover_chats() {
  local root="$1" proj d name seen="" group folder mode judged
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)

  while IFS="$MK_TAB" read -r group folder mode; do
    [ "$mode" = imported ] || continue
    [ -n "$folder" ] && [ -d "$proj/$folder" ] || continue
    case "$seen" in *"$MK_TAB$folder$MK_TAB"*) continue ;; esac
    seen="$seen$MK_TAB$folder$MK_TAB"
    printf '%s\t%s\tall\n' "$group" "$folder"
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
    seen="$seen$MK_TAB$name$MK_TAB"
    printf '%s\t%s\t%s\n' "${judged%"$MK_TAB"*}" "$name" "${judged##*"$MK_TAB"}"
  done
  return 0
}

# CLI "discover".
mk_discover() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh discover <root>" >&2; return 2; }
  mk_discover_chats "$1"
}

# mk_outside_chats <root>: CLI "outside-chats". "hidden-folder<TAB>n" per folder, where n is the number of
# its "outside" chats (started outside the project, with a stamp inside it). Folders with none are left out.
mk_outside_chats() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh outside-chats <root>" >&2; return 2; }
  local root proj group folder mode n
  root=$(mk_abs_path "$1")
  proj=$(mk_projects_dir)
  while IFS="$MK_TAB" read -r group folder mode; do
    [ -n "$folder" ] || continue
    n=$(_mk_folder_files "$root" "$proj/$folder" "$mode" | grep -c "^outside$MK_TAB" | tr -d ' ')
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

# _mk_folder_shared <root> <folder-path>: succeeds when the "all" folder holds a look-alike chat, so its
# memories may belong to another folder with a look-alike name.
_mk_folder_shared() {
  _mk_folder_files "$1" "$2" all | grep -q -v "^own$MK_TAB"
}

# mk_hidden_memory_todo <root> <hidden-folder>: memory file names in that folder not yet recorded as sorted.
# Prints nothing unless discovery lists the folder as "all" and it is not shared: a "part" folder's
# memories, and those of a folder that holds a look-alike chat, are never offered.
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
  _mk_folder_shared "$root" "$(mk_projects_dir)/$2" && return 0
  _mk_hm_todo "$root" "$2"
}

# mk_hidden_memory <root>: one row per "all" folder with memory files:
# "todo<TAB>hidden-folder<TAB>files-not-yet-sorted", "done<TAB>hidden-folder<TAB>all-files", or
# "shared<TAB>hidden-folder<TAB>all-files" when the folder holds a look-alike chat (nothing is sorted in).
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
    if _mk_folder_shared "$root" "$proj/$folder"; then
      printf 'shared\t%s\t%s\n' "$folder" "$total"
      continue
    fi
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

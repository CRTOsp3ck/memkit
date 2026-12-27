# Decides which hidden chat folders and which chat files belong to a project.
#
# Claude Code keeps one hidden folder per folder a session was started in. Each chat file carries a "cwd"
# stamp for every folder its session worked in; its first stamp is the folder it was started in.
# "Inside the root" is always decided by _mk_inside_into (the strings, then the file system).
#
# Folders (for a root):
#   all   some chat in it was started inside the root (its first stamp is inside), or import recorded it
#         (record mode "imported"), or the user names it with --extra. The folder's name is not used.
#   part  no such evidence, but some chat in it carries a stamp inside the root.
#   (no row) anything else.
# Files in an "all" folder, unless the user named the folder with --extra (then every file is packed):
#   1. written here by import (record "imported-chat", whatever its stamps): own;
#   2. first stamp inside the root: own;
#   3. first stamp outside the root (whatever its folder name): never own. "outside" if it also carries a stamp
#      inside the root (packed only with --include-outside), else "foreign" (never packed);
#   4. no stamp: own, unless the folder holds a file that fell under rule 3; then "foreign".
# Files in a "part" folder: "outside" if they carry a stamp inside the root; nothing else counts.

MK_NL=$'\n'

# A path stamp as written in a chat file, but only when its value is an absolute path (after
# mk_norm_path it starts with "/"): "/...", "\..." (written "\\..."), "C:", "C:/..." or "C:\..." (written
# "C:\\..."). A stamp is a folder a session worked in, and those are always absolute. Relative values ("src",
# ".", "..") and empty ones come from tool inputs and are never stamps. The value is read with its JSON escapes:
# a backslash and the character after it are part of it, so an escaped quote (\") does not end it.
# grep -E and awk both use this one pattern; every reader of stamps goes through it.
MK_STAMP_ERE='"cwd":"(/([^"\\]|\\.)*|\\\\([^"\\]|\\.)*|[A-Za-z]:|[A-Za-z]:(/|\\\\)([^"\\]|\\.)*)"'

# _mk_has_chats <folder-path>: succeeds when the folder holds at least one <id>.jsonl file.
_mk_has_chats() {
  local f
  for f in "$1"/*.jsonl; do
    [ -f "$f" ] && return 0
  done
  return 1
}

# _mk_chats_exec <folder-path> <command> [args...]: runs the command on the folder's <id>.jsonl files, the
# file names added in batches (find -exec ... {} +), so no folder is too big for one command line. The names
# come out as "<folder-path>/<id>.jsonl", the same form as the glob "<folder-path>"/*.jsonl. Errors are not
# hidden. Its exit status is not used: grep's "no match" is not an error.
_mk_chats_exec() {
  local d="$1"
  shift
  find "$d" -mindepth 1 -maxdepth 1 -name '*.jsonl' ! -name '.*' \( -type f -o -type l \) -exec "$@" {} +
  return 0
}

# _mk_raw_stamps <folder-path>: distinct stamps of its chats, exactly as written.
_mk_raw_stamps() {
  _mk_has_chats "$1" || return 0
  _mk_chats_exec "$1" env LC_ALL=C grep -ohE -e "$MK_STAMP_ERE" -- | LC_ALL=C sort -u
  return 0
}

# _mk_first_stamps <chat-file>...: "chat-file<TAB>first stamp" for each file that has a stamp, the first
# in file order (the folder its session was started in), exactly as written.
_mk_first_stamps() {
  MK_STAMP_ERE="$MK_STAMP_ERE" LC_ALL=C awk "$MK_FIRST_AWK" "$@" 2>/dev/null
  return 0
}
# Each file is read with getline in BEGIN: a file that cannot be read is named on stderr and skipped (it has no
# stamp then), and never stops the files after it.
MK_FIRST_AWK='
    BEGIN {
      ere = ENVIRON["MK_STAMP_ERE"]
      for (i = 1; i < ARGC; i++) {
        f = ARGV[i]
        while ((r = (getline line < f)) > 0)
          if (match(line, ere)) { print f "\t" substr(line, RSTART, RLENGTH); break }
        if (r < 0) print "memkit: could not read " f > "/dev/stderr"
        close(f)
      }
      exit
    }
  '

# _mk_first_stamps_dir <folder-path>: _mk_first_stamps for every chat file of the folder, in batches.
_mk_first_stamps_dir() {
  _mk_has_chats "$1" || return 0
  _mk_chats_exec "$1" env MK_STAMP_ERE="$MK_STAMP_ERE" LC_ALL=C awk "$MK_FIRST_AWK"
  return 0
}

# _mk_stamp_into <raw-stamp>: sets MK_R to its path, JSON escapes (\\ and \") undone. Pure shell.
_mk_stamp_into() {
  local x="${1#\"cwd\":\"}"
  _mk_json_unescape_into "${x%\"}"
}

# _mk_inside_into <root> <path>: the one test for "inside the root". Sets MK_R to the path relative to the
# root ("." for the root itself) and succeeds when the path is the root or inside it; fails otherwise.
# First by the strings (_mk_rel_into). Then, only for an absolute path whose folder exists on this device,
# by the file system: walking up from it, a folder that is the same folder as the root ([ -ef ]) makes it
# inside, with the part walked as its relative path. That catches another letter case on a file system that
# ignores case, and a root reached through a symlink. Each step must shorten the path, so the walk always
# ends. A folder that does not exist is judged by the strings alone. Pure shell: no subprocess.
_mk_inside_into() {
  local d up rel=""
  [ -n "$2" ] || return 1
  _mk_rel_into "$1" "$2" && return 0
  [ -d "$1" ] || return 1
  _mk_norm_into "$2"
  d="$MK_R"
  case "$d" in /*) ;; *) return 1 ;; esac
  while [ -d "$d" ]; do
    if [ "$d" -ef "$1" ]; then
      MK_R="${rel:-.}"
      return 0
    fi
    up="${d%/*}"
    [ -n "$up" ] || up=/
    [ "${#up}" -lt "${#d}" ] || return 1
    rel="${d##*/}${rel:+/$rel}"
    d="$up"
  done
  return 1
}

# _mk_inside_rel <root> <path>: _mk_inside_into, printing the relative path.
_mk_inside_rel() {
  _mk_inside_into "$1" "$2" || return 1
  printf '%s\n' "$MK_R"
}

# _mk_judge_into <root> <raw-stamp>: sets MK_J to "in" (inside the root; MK_REL is its relative path) or
# "out" (outside it).
_mk_judge_into() {
  _mk_stamp_into "$2"
  if _mk_inside_into "$1" "$MK_R"; then
    MK_J=in
    MK_REL="$MK_R"
    return 0
  fi
  MK_J=out
  return 0
}

# _mk_judge_folder <root> <folder-path>: judges each distinct stamp of the folder once and sets MK_INS
# (stamps inside the root) and MK_OUTS (stamps outside it), one per line, each line ending in a newline, and
# MK_INRELS ("relative-path<TAB>stamp" lines for the inside ones).
_mk_judge_folder() {
  local raw
  MK_INS="" MK_OUTS="" MK_INRELS=""
  while IFS= read -r raw; do
    [ -n "$raw" ] || continue
    _mk_judge_into "$1" "$raw"
    case "$MK_J" in
      in) MK_INS="$MK_INS$raw$MK_NL"; MK_INRELS="$MK_INRELS$MK_REL$MK_TAB$raw$MK_NL" ;;
      out) MK_OUTS="$MK_OUTS$raw$MK_NL" ;;
    esac
  done <<EOF2
$(_mk_raw_stamps "$2")
EOF2
}

# _mk_grep_inside <folder-path>: the chat files in the folder that hold a stamp listed in MK_INS (set by
# _mk_judge_folder), one path per line.
_mk_grep_inside() {
  local raw n=0
  local -a pats
  while IFS= read -r raw; do
    [ -n "$raw" ] || continue
    pats[n]="-e"
    pats[n + 1]="$raw"
    n=$((n + 2))
  done <<EOF2
$MK_INS
EOF2
  [ "$n" -gt 0 ] || return 0
  _mk_chats_exec "$1" grep -l -F "${pats[@]}" --
  return 0
}

# _mk_started_in <root> <chat-file>: succeeds when the chat's first stamp is the root itself.
_mk_started_in() {
  local first
  first=$(_mk_first_stamps "$2" | cut -f 2-)
  [ -n "$first" ] || return 1
  _mk_stamp_into "$first"
  _mk_inside_into "$1" "$MK_R" && [ "$MK_R" = "." ]
}

# _mk_folder_judge <root> <folder-path>: sets MK_FJ to "group<TAB>all|part" from the folder's stamps, or
# to "" when no stamp is inside the root. The group is the path, relative to the root, of the stamp whose
# slug is the folder's name, else the shortest one inside the root. (The name picks only the group; it never
# decides what is packed.)
_mk_folder_judge() {
  local root="$1" d="$2" name rel raw p best="" bestlen=0 group="" f mode=part
  MK_FJ=""
  name="${d##*/}"
  _mk_judge_folder "$root" "$d"
  [ -n "$MK_INS" ] || return 0
  while IFS="$MK_TAB" read -r rel raw; do
    [ -n "$raw" ] || continue
    _mk_stamp_into "$raw"
    p="$MK_R"
    if [ "${#p}" -eq "${#name}" ] && [ "$(mk_slug "$p")" = "$name" ]; then
      group="$rel"
    fi
    if [ -z "$best" ] || [ "${#rel}" -lt "$bestlen" ]; then
      best="$rel"
      bestlen="${#rel}"
    fi
  done <<EOF2
$MK_INRELS
EOF2
  [ -n "$group" ] || group="$best"
  while IFS="$MK_TAB" read -r f raw; do
    case "$MK_NL$MK_INS" in *"$MK_NL$raw$MK_NL"*) mode=all; break ;; esac
  done <<EOF2
$(_mk_first_stamps_dir "$d")
EOF2
  MK_FJ="$group$MK_TAB$mode"
}

# _mk_folder_files <root> <folder-path> <all|part>: "own|outside|foreign<TAB>chat-file" lines, by the rules
# at the top of this file. In a "part" folder only "outside" lines are printed.
_mk_folder_files() {
  local root="$1" d="$2" raw firsts f id imported inside started_out=0 n=0 seen=0
  _mk_has_chats "$d" || return 0
  if [ "$3" = part ]; then
    _mk_judge_folder "$root" "$d"
    while IFS= read -r f; do
      [ -n "$f" ] && printf 'outside\t%s\n' "$f"
    done <<EOF2
$(_mk_grep_inside "$d")
EOF2
    return 0
  fi
  _mk_judge_folder "$root" "$d"
  if [ -z "$MK_OUTS" ]; then
    # No stamp in the folder is outside the root, so no chat in it was started outside (rules 2 and 4).
    for f in "$d"/*.jsonl; do
      [ -f "$f" ] && printf 'own\t%s\n' "$f"
    done
    return 0
  fi
  # Rule 1: chats that import wrote here are the project's own, whatever their stamps say.
  imported="$MK_NL$(mk_record_list "$root" imported-chat)$MK_NL"
  inside="$MK_NL$(_mk_grep_inside "$d")$MK_NL"
  firsts=$(_mk_first_stamps_dir "$d")
  while IFS="$MK_TAB" read -r f raw; do
    [ -n "$f" ] || continue
    seen=$((seen + 1))
    id="${f##*/}"
    case "$imported" in *"$MK_NL${id%.jsonl}$MK_NL"*) printf 'own\t%s\n' "$f"; continue ;; esac
    # Rule 2: started inside the root.
    case "$MK_NL$MK_INS" in *"$MK_NL$raw$MK_NL"*) printf 'own\t%s\n' "$f"; continue ;; esac
    # Rule 3: started outside the root, whatever its folder name.
    started_out=1
    case "$inside" in
      *"$MK_NL$f$MK_NL"*) printf 'outside\t%s\n' "$f" ;;
      *) printf 'foreign\t%s\n' "$f" ;;
    esac
  done <<EOF2
$firsts
EOF2
  for f in "$d"/*.jsonl; do
    [ -f "$f" ] && n=$((n + 1))
  done
  [ "$n" -gt "$seen" ] || return 0
  # Rule 4: chats with no stamp. Nobody can tell whose they are if the folder holds a chat started outside.
  for f in "$d"/*.jsonl; do
    [ -f "$f" ] || continue
    case "$MK_NL$firsts$MK_NL" in *"$MK_NL$f$MK_TAB"*) continue ;; esac
    id="${f##*/}"
    case "$imported" in *"$MK_NL${id%.jsonl}$MK_NL"*) printf 'own\t%s\n' "$f"; continue ;; esac
    if [ "$started_out" -eq 1 ]; then
      printf 'foreign\t%s\n' "$f"
    else
      printf 'own\t%s\n' "$f"
    fi
  done
}

# mk_discover_chats <root>: rows of "group<TAB>hidden-folder<TAB>all|part".
# Only record lines written by import (mode "imported") count; every other folder is judged from its stamps.
# Two names for one folder on disk (letter case on a file system that ignores it) give one row.
mk_discover_chats() {
  local root="$1" proj d name seen="" group folder mode
  root=$(mk_abs_path "$root")
  proj=$(mk_projects_dir)

  while IFS="$MK_TAB" read -r group folder mode; do
    [ "$mode" = imported ] || continue
    [ -n "$folder" ] && [ -d "$proj/$folder" ] || continue
    _mk_listed "$proj" "$seen" "$folder" && continue
    seen="$seen$folder$MK_NL"
    printf '%s\t%s\tall\n' "$group" "$folder"
  done <<EOF2
$(mk_record_list "$root" chats)
EOF2

  for d in "$proj"/*/; do
    [ -d "$d" ] || continue
    name="${d%/}"
    name="${name##*/}"
    _mk_listed "$proj" "$seen" "$name" && continue
    _mk_folder_judge "$root" "${d%/}"
    [ -n "$MK_FJ" ] || continue
    seen="$seen$name$MK_NL"
    printf '%s\t%s\t%s\n' "${MK_FJ%"$MK_TAB"*}" "$name" "${MK_FJ##*"$MK_TAB"}"
  done
  return 0
}

# _mk_listed <projects-dir> <listed-names> <name>: succeeds when <name> is one of the listed folder names
# (one per line), or the same folder on disk as one of them.
_mk_listed() {
  local s
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    [ "$s" = "$3" ] && return 0
    [ "$1/$s" -ef "$1/$3" ] && return 0
  done <<EOF2
$2
EOF2
  return 1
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

# _mk_folder_shared <root> <folder-path>: succeeds when the "all" folder holds a chat started outside the root
# (rule 3), so its memories may belong to another start folder that shares this hidden folder.
_mk_folder_shared() {
  _mk_folder_files "$1" "$2" all | grep -q -v "^own$MK_TAB"
}

# mk_hidden_memory_todo <root> <hidden-folder>: memory file names in that folder not yet recorded as sorted.
# Prints nothing unless discovery lists the folder as "all" and it is not shared: a "part" folder's
# memories, and those of a folder that holds a chat started outside the root, are never offered.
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
# "shared<TAB>hidden-folder<TAB>all-files" when the folder holds a chat started outside the root (nothing is sorted in).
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

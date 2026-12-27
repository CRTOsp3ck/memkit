# Memory mechanics: skeleton, areas, merge rule, review list, drift check.
# A project's memory lives in <root>/.claude/memory/. MEMORY.md lists areas only;
# each area is a folder with an INDEX.md and one .md file per memory.

MK_TEMPLATES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../templates" 2>/dev/null && pwd)"
MK_AREA_MARKER='<!-- memkit:areas -->'

# _mk_mem_glob <name>: escapes find -name pattern characters.
_mk_mem_glob() {
  printf '%s\n' "$1" | sed 's/[][*?\\]/\\&/g'
}

# _mk_mem_structural <relative-path>: succeeds for MEMORY.md, map.md, .memkit-id, any INDEX.md.
_mk_mem_structural() {
  case "$1" in
    MEMORY.md|map.md|.memkit-id|INDEX.md|*/INDEX.md) return 0 ;;
  esac
  return 1
}

# _mk_set_aside_name <file-name>: succeeds for a set-aside copy (*.incoming.md or *.incoming).
_mk_set_aside_name() {
  case "$1" in
    ?*.incoming.md|?*.incoming) return 0 ;;
  esac
  return 1
}

# _mk_mem_area_ok <area>: fails, with a message, for an empty name, one with a /, or one starting with a dot.
_mk_mem_area_ok() {
  case "$1" in
    ""|*/*|.*) echo "memkit: an area name must not be empty, contain /, or start with a dot: $1" >&2; return 1 ;;
  esac
  return 0
}

# _mk_mem_files <memory-dir>: relative paths of every memory (not structural, not *.incoming.md, not under archive/).
_mk_mem_files() {
  local mem="${1%/}" f rel
  while IFS= read -r f; do
    rel="${f#"$mem"/}"
    _mk_mem_structural "$rel" && continue
    case "$rel" in archive/*) continue ;; esac
    printf '%s\n' "$rel"
  done <<EOF2
$(find -H "$mem" -type f -name '*.md' ! -name '*.incoming.md' | sort)
EOF2
}

# _mk_mem_index_text <area>: the starting text of an area's INDEX.md.
_mk_mem_index_text() {
  printf '# %s\n\n## Always for this area\n\n## Memories\n\n' "$1"
}

# mk_init_memory <root>: makes the memory skeleton; anything already there stays as it is.
mk_init_memory() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh init-memory <root>" >&2; return 2; }
  local root mem a tmpl="$MK_TEMPLATES_DIR/MEMORY-header.md"
  root=$(mk_abs_path "${1%/}")
  [ -d "$root" ] || { echo "memkit: not a folder: $root" >&2; return 2; }
  _mk_refuse_home "$root" && return 2
  [ -f "$tmpl" ] || { echo "memkit: template not found: $tmpl" >&2; return 1; }
  mem="$root/.claude/memory"
  mkdir -p -- "$mem/working-rules" "$mem/unsorted" "$mem/archive" || return 1
  [ -e "$mem/MEMORY.md" ] || _mk_u_put "$tmpl" "$mem/MEMORY.md" || return 1
  for a in working-rules unsorted; do
    [ -e "$mem/$a/INDEX.md" ] || _mk_mem_index_text "$a" > "$mem/$a/INDEX.md" || return 1
  done
  mk_project_id "$root" >/dev/null || return 1
  return 0
}

# mk_add_area <memory-dir> <area> <description>: makes the area and lists it in MEMORY.md.
mk_add_area() {
  [ $# -eq 3 ] || { echo "usage: memkit.sh add-area <memory-dir> <area> <description>" >&2; return 2; }
  local mem="${1%/}" area="$2" desc="$3" file line tmp
  _mk_mem_area_ok "$area" || return 2
  file="$mem/MEMORY.md"
  # A line saved with a Windows ending (CRLF) still matches: the carriage return is dropped for matching.
  if [ ! -f "$file" ] || ! tr -d '\r' < "$file" | grep -Fxq -- "$MK_AREA_MARKER"; then
    echo "memkit: $file is missing or has no $MK_AREA_MARKER line; run init-memory first" >&2
    return 2
  fi
  mkdir -p -- "$mem/$area" || return 1
  [ -e "$mem/$area/INDEX.md" ] || _mk_mem_index_text "$area" > "$mem/$area/INDEX.md" || return 1
  grep -Fq -- "- [$area]($area/INDEX.md)" "$file" && return 0
  line="- [$area]($area/INDEX.md) — $desc"
  tmp="$file.memkit-tmp"
  # The new line goes at the end of the list that follows the marker, with the same line ending as the marker
  # line (CRLF in a file a Windows editor saved), so the file never mixes endings.
  NEWLINE="$line" MARKER="$MK_AREA_MARKER" awk '
    { l = $0; cr = ""; if (sub(/\r$/, "", l)) cr = "\r" }
    state == 1 && l !~ /^- \[/ { print ENVIRON["NEWLINE"] eol; state = 2 }
    { print }
    l == ENVIRON["MARKER"] && state == 0 { state = 1; eol = cr }
    END { if (state == 1) print ENVIRON["NEWLINE"] eol }
  ' "$file" > "$tmp" || { rm -f -- "$tmp"; return 1; }
  mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; echo "memkit: could not write $file" >&2; return 1; }
}

# mk_memory_find <memory-dir> <file-name>: relative paths of files with that name, in any area or archive/.
mk_memory_find() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh memory-find <memory-dir> <file-name>" >&2; return 2; }
  local mem="${1%/}" f
  [ -d "$mem" ] || return 0
  while IFS= read -r f; do
    [ -n "$f" ] && printf '%s\n' "${f#"$mem"/}"
  done <<EOF2
$(find -H "$mem" -type f -name "$(_mk_mem_glob "$2")" | sort)
EOF2
  return 0
}

# _mk_mem_set_aside <from> <to-incoming-file>: writes the .incoming.md copy unless the same one is there.
_mk_mem_set_aside() {
  if [ -e "$2" ] && cmp -s -- "$1" "$2"; then return 0; fi
  _mk_u_put "$1" "$2"
}

# _mk_mem_places <memory-dir> <name>: where a memory of that name lives (structural files are not memories).
_mk_mem_places() {
  local p
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    _mk_mem_structural "$p" || printf '%s\n' "$p"
  done <<EOF2
$(mk_memory_find "$1" "$2")
EOF2
}

# _mk_mem_add <from> <to>: puts a new memory in place and counts it as added. The one guard against
# replacing a local file: if <to> exists (a name that differs only in case, say), the copy is set
# aside as <to>.incoming.md and counted as incoming instead.
_mk_mem_add() {
  mkdir -p -- "$(dirname "$2")" || return 1
  if [ -e "$2" ] || [ -L "$2" ]; then
    _mk_mem_set_aside "$1" "${2%.md}.incoming.md" || return 1
    MK_M_INCOMING=$((MK_M_INCOMING + 1))
    return 0
  fi
  _mk_u_put "$1" "$2" || return 1
  MK_M_ADDED=$((MK_M_ADDED + 1))
}

# _mk_mem_merge_one <incoming-dir> <memory-dir> <relative-path>: handles one incoming file; sets MK_M_* counts.
_mk_mem_merge_one() {
  local inc="$1" mem="$2" rel="$3" name dir places n
  name="${rel##*/}"
  case "$rel" in */*) dir="${rel%/*}" ;; *) dir="" ;; esac
  case "$name" in *.memkit-tmp|*.incoming.md) return 0 ;; esac
  if _mk_mem_structural "$rel"; then
    if [ ! -e "$mem/$rel" ]; then
      mkdir -p -- "$(dirname "$mem/$rel")" || return 1
      _mk_u_put "$inc/$rel" "$mem/$rel" || return 1
    elif [ "$name" != .memkit-id ] && ! cmp -s -- "$inc/$rel" "$mem/$rel"; then
      _mk_mem_set_aside "$inc/$rel" "${mem}/${rel%.md}.incoming.md" || return 1
    fi
    return 0
  fi
  case "$name" in
    *.md) ;;
    *) [ -e "$mem/$rel" ] && return 0
       mkdir -p -- "$(dirname "$mem/$rel")" || return 1
       _mk_u_put "$inc/$rel" "$mem/$rel"
       return $? ;;
  esac
  places=""
  if [ "$MK_M_FRESH" != 1 ]; then
    places=$(_mk_mem_places "$mem" "$name")
  fi
  n=0
  [ -z "$places" ] || n=$(printf '%s\n' "$places" | wc -l | tr -d ' ')
  if [ "$n" -eq 0 ]; then
    _mk_mem_add "$inc/$rel" "$mem/$rel" || return 1
  elif [ "$n" -eq 1 ]; then
    if cmp -s -- "$inc/$rel" "$mem/$places"; then
      MK_M_SAME=$((MK_M_SAME + 1))
    else
      _mk_mem_set_aside "$inc/$rel" "$mem/${places%.md}.incoming.md" || return 1
      MK_M_INCOMING=$((MK_M_INCOMING + 1))
    fi
  else
    mkdir -p -- "$(dirname "$mem/$rel")" || return 1
    _mk_mem_set_aside "$inc/$rel" "$mem/${rel%.md}.incoming.md" || return 1
    MK_M_AMBIGUOUS=$((MK_M_AMBIGUOUS + 1))
    printf 'ambiguous\t%s\t%s\n' "$name" "$(printf '%s\n' "$places" | tr '\n' ',' | sed 's/,$//')" >&2
  fi
  return 0
}

# mk_memory_merge <incoming-dir> <memory-dir> <backup-dir>: merges memories; never overwrites a local file.
# The local folder is copied to <backup-dir>/memory first. Prints memory_added/same/incoming/ambiguous.
mk_memory_merge() {
  [ $# -eq 3 ] || { echo "usage: memkit.sh memory-merge <incoming-dir> <memory-dir> <backup-dir>" >&2; return 2; }
  local inc="${1%/}" mem="${2%/}" bk="${3%/}" dest f rel
  local MK_CP_STOPPED="merge stopped; files already written stay, run it again to carry on"
  [ -d "$inc" ] || { echo "memkit: not a folder: $inc" >&2; return 2; }
  MK_M_FRESH=0
  if [ -d "$mem" ]; then
    dest=$(_mk_free_path "$bk/memory")
    mkdir -p -- "$dest" || { echo "memkit: could not make the backups folder $dest" >&2; return 1; }
    _mk_cp -pR "$mem/." "$dest/" || return 1
  else
    MK_M_FRESH=1
    mkdir -p -- "$mem" || return 1
  fi
  MK_M_ADDED=0 MK_M_SAME=0 MK_M_INCOMING=0 MK_M_AMBIGUOUS=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    rel="${f#"$inc"/}"
    _mk_mem_merge_one "$inc" "$mem" "$rel" || return 1
  done <<EOF2
$(find "$inc" -type f | sort)
EOF2
  printf 'memory_added=%s\nmemory_same=%s\nmemory_incoming=%s\nmemory_ambiguous=%s\n' \
    "$MK_M_ADDED" "$MK_M_SAME" "$MK_M_INCOMING" "$MK_M_AMBIGUOUS"
}

# _mk_mem_modified <file>: the modified: value from the frontmatter, or empty.
_mk_mem_modified() {
  awk '
    { sub(/\r$/, "") }
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    /^[ \t]*modified:/ { sub(/^[ \t]*modified:[ \t]*/, ""); gsub(/["\r]/, ""); print; exit }
  ' "$1"
}

# _mk_mem_review_by <file>: the date of the **Review by:** line, or empty.
_mk_mem_review_by() {
  sed -n 's/^\*\*Review by:\*\* *\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\).*/\1/p' "$1" | head -n 1
}

# _mk_date_part <value>: the leading YYYY-MM-DD of a date or timestamp, or empty.
_mk_date_part() {
  case "$1" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*) printf '%s\n' "${1%"${1#??????????}"}" ;;
  esac
}

# _mk_reviewed_on <reviewed-lines> <file-name>: the latest date recorded for that file name, or empty.
_mk_reviewed_on() {
  [ -n "$1" ] || return 0
  printf '%s\n' "$1" | NAME="$2" awk -F '\t' '$1 == ENVIRON["NAME"] && $2 > d { d = $2 } END { if (d != "") print d }'
}

# mk_review_list <memory-dir> [today]: rows status<TAB>review-by<TAB>modified<TAB>path, in review order:
# past their review date first, then the ones not looked at for longest (the later of modified and the
# date last reviewed on this device, from <root>/.claude/memkit.local when <memory-dir> is <root>/.claude/memory).
mk_review_list() {
  [ $# -ge 1 ] || { echo "usage: memkit.sh review-list <memory-dir> [today=YYYY-MM-DD]" >&2; return 2; }
  local mem="${1%/}" today="${2#today=}" rel by mod status group key seen reviewed=""
  [ -n "$today" ] || today=$(date +%Y-%m-%d)
  [ -d "$mem" ] || { echo "memkit: not a folder: $mem" >&2; return 2; }
  case "$mem" in
    */.claude/memory) reviewed=$(mk_record_list "${mem%/.claude/memory}" reviewed) ;;
  esac
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    by=$(_mk_mem_review_by "$mem/$rel")
    mod=$(_mk_mem_modified "$mem/$rel")
    if [ -z "$by" ]; then status=undated; elif [ "$by" \< "$today" ]; then status=overdue; else status=dated; fi
    if [ "$status" = overdue ]; then group=0 key="$by"; else group=1 key="$mod"; fi
    if [ "$group" = 1 ] && [ -n "$reviewed" ]; then
      seen=$(_mk_reviewed_on "$reviewed" "${rel##*/}")
      if [ -n "$seen" ]; then
        key=$(_mk_date_part "$mod")
        [ "$seen" \> "$key" ] && key="$seen"
      fi
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$group" "$key" "$rel" "$status" "$by" "$mod" "$rel"
  done <<EOF2 | LC_ALL=C sort -t "$MK_TAB" -k1,1 -k2,2 -k3,3 | cut -f4-
$(_mk_mem_files "$mem")
EOF2
  return 0
}

# _mk_mem_link_target <line>: the target of the first markdown link on the line, or empty.
_mk_mem_link_target() {
  printf '%s\n' "$1" | sed -n 's/^[^]]*\]\(([^)]*)\).*$/\1/p' | sed 's/^(//; s/)$//'
}

# _mk_mem_clean_target <link target>: the path part of a link target: a ` "title"` and a `#part` cut off.
_mk_mem_clean_target() {
  local t="${1%% \"*}"
  printf '%s\n' "${t%%#*}"
}

# _mk_mem_stray_target <MEMORY.md line>: for a list line whose first link is a plain path to a .md file inside
# the memory folder (no scheme, not starting with # or /, no .. part) and not an area link (<area>/INDEX.md),
# prints that path with any #anchor cut off. Prints nothing for any other line.
_mk_mem_stray_target() {
  local l="${1#"${1%%[![:space:]]*}"}" t
  case "$l" in [-*+][[:space:]]*) ;; *) return 0 ;; esac
  t=$(_mk_mem_link_target "$1")
  t="${t%% \"*}"
  case "$t" in ""|\#*|/*|*:*) return 0 ;; esac
  case "/$t/" in */../*) return 0 ;; esac
  t="${t%%#*}"
  case "$t" in */INDEX.md) return 0 ;; *.md) printf '%s\n' "$t" ;; esac
}

# _mk_mem_index_lines <INDEX.md>: the lines that list memories. If the file has a "## Memories" heading,
# only the list lines under it (up to the next # or ## heading); otherwise every line. Carriage returns (a file
# saved with Windows line endings) are dropped, so they never stop a match.
_mk_mem_index_lines() {
  if tr -d '\r' < "$1" | grep -q "^## Memories[[:space:]]*$"; then
    tr -d '\r' < "$1" | awk '/^## Memories[ \t]*$/ { s = 1; next } /^##? / { s = 0 } s && /^[ \t]*[-*+][ \t]/'
  else
    tr -d '\r' < "$1"
  fi
}

# mk_check_drift <memory-dir>: rows for anything out of line with the filing rules; empty means none.
mk_check_drift() {
  [ $# -eq 1 ] || { echo "usage: memkit.sh check-drift <memory-dir>" >&2; return 2; }
  local mem="${1%/}" line t rel dir name idx f
  [ -d "$mem" ] || { echo "memkit: not a folder: $mem" >&2; return 2; }
  if [ -f "$mem/MEMORY.md" ]; then
    while IFS= read -r line; do
      line="${line%$'\r'}"
      t=$(_mk_mem_stray_target "$line")
      [ -n "$t" ] && printf 'stray-top-line\t%s\t%s\n' "$t" "$line"
    done < "$mem/MEMORY.md"
  fi
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    name="${rel##*/}"
    case "$rel" in */*) dir="${rel%/*}/" ;; *) dir="" ;; esac
    idx="$mem/${dir}INDEX.md"
    # Any link on an index line counts, with a ` "title"` or a `#part` cut off: `](a.md#when)` is a line for a.md.
    if [ ! -f "$idx" ] ||
      ! _mk_mem_index_lines "$idx" | grep -o '[]]([^)]*)' | sed 's/^](//; s/)$//; s/ ".*$//; s/#.*$//' | grep -Fxq -- "$name"; then
      printf 'no-index-line\t%s\n' "$rel"
    fi
    case "$rel" in unsorted/*) printf 'unsorted\t%s\n' "$rel" ;; esac
  done <<EOF2
$(_mk_mem_files "$mem")
EOF2
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    rel="${f#"$mem"/}"
    case "$rel" in archive/*) continue ;; esac
    while IFS= read -r line; do
      t=$(_mk_mem_clean_target "$(_mk_mem_link_target "$line")")
      # Only a relative path to a .md file can be dead: a link with a scheme (mailto:, https:), an absolute
      # path, a #part on its own, or a link to anything else is left alone.
      case "$t" in ""|*:*|/*) continue ;; *.md) ;; *) continue ;; esac
      [ -e "${f%/*}/$t" ] || printf 'dead-index-line\t%s\t%s\n' "$rel" "$t"
    done <<EOF3
$(_mk_mem_index_lines "$f")
EOF3
  done <<EOF2
$(find -H "$mem" -type f -name INDEX.md | sort)
EOF2
  while IFS= read -r f; do
    [ -n "$f" ] && printf 'incoming\t%s\n' "${f#"$mem"/}"
  done <<EOF2
$(find -H "$mem" -type f -name '*.incoming.md' | sort)
EOF2
  return 0
}

# _mk_rel_inside <root> <path>: prints <path> relative to <root> (an existing absolute folder). <path> is
# relative to <root> or absolute inside it, with no ".." part and not the root itself. Returns 2 otherwise.
_mk_rel_inside() {
  local rel
  case "$2" in
    /*|[A-Za-z]:*) rel=$(mk_rel_path "$1" "$2") || { echo "memkit: not inside $1: $2" >&2; return 2; } ;;
    *) rel="${2#./}" ;;
  esac
  case "/$rel/" in
    //|/./|*/../*) echo "memkit: not a file inside $1: $2" >&2; return 2 ;;
  esac
  printf '%s\n' "$rel"
}

# _mk_free_path <path>: <path> if nothing is there, else the first free <path>.1, <path>.2, ...
_mk_free_path() {
  local n=1
  if [ ! -e "$1" ] && [ ! -L "$1" ]; then printf '%s\n' "$1"; return 0; fi
  while [ -e "$1.$n" ] || [ -L "$1.$n" ]; do n=$((n + 1)); done
  printf '%s\n' "$1.$n"
}

# mk_backup <root> <path>: copies a regular file inside <root> (file time kept) to
# <root>/.claude/memkit-backups/<stamp>/<same relative path>. The source is not touched; nothing is overwritten.
mk_backup() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh backup <root> <path>" >&2; return 2; }
  local root rel dest
  root=$(mk_abs_path "${1%/}")
  [ -d "$root" ] || { echo "memkit: not a folder: $root" >&2; return 2; }
  rel=$(_mk_rel_inside "$root" "$2") || return 2
  if [ -L "$root/$rel" ] || [ ! -f "$root/$rel" ]; then
    echo "memkit: not a regular file: $root/$rel" >&2
    return 2
  fi
  dest=$(_mk_free_path "$root/.claude/memkit-backups/$(_mk_stamp)/$rel")
  mkdir -p -- "$(dirname "$dest")" || { echo "memkit: could not make the backups folder for $dest" >&2; return 1; }
  MK_CP_STOPPED="backup not made" _mk_cp -p "$root/$rel" "$dest" || return 1
  printf 'backup\t%s\n' "$dest"
}

# mk_resolve_incoming <root> <path>: moves a set-aside copy (*.incoming.md or *.incoming) inside <root>
# to <root>/.claude/memkit-backups/<stamp>/resolved/<same relative path>. Never deletes, never overwrites.
mk_resolve_incoming() {
  [ $# -eq 2 ] || { echo "usage: memkit.sh resolve-incoming <root> <path>" >&2; return 2; }
  local root rel name dest
  root=$(mk_abs_path "${1%/}")
  [ -d "$root" ] || { echo "memkit: not a folder: $root" >&2; return 2; }
  rel=$(_mk_rel_inside "$root" "$2") || return 2
  name="${rel##*/}"
  _mk_set_aside_name "$name" || { echo "memkit: not a set-aside copy (*.incoming.md or *.incoming): $2" >&2; return 2; }
  [ -f "$root/$rel" ] || { echo "memkit: no such file: $root/$rel" >&2; return 2; }
  dest=$(_mk_free_path "$root/.claude/memkit-backups/$(_mk_stamp)/resolved/$rel")
  mkdir -p -- "$(dirname "$dest")" || return 1
  mv -- "$root/$rel" "$dest" || { echo "memkit: could not move $root/$rel" >&2; return 1; }
  printf 'moved\t%s\n' "$dest"
}

# mk_memory_move <memory-dir> <path> <area>: moves the memory at <path> (relative to <memory-dir>) to
# <memory-dir>/<area>/<same file name>, making the area folder if needed. Never overwrites; touches no
# index file. Prints moved<TAB><new path relative to memory-dir>.
mk_memory_move() {
  [ $# -eq 3 ] || { echo "usage: memkit.sh move-memory <memory-dir> <path> <area>" >&2; return 2; }
  local mem area="$3" rel name dir dest
  mem=$(mk_abs_path "${1%/}")
  [ -d "$mem" ] || { echo "memkit: not a folder: $mem" >&2; return 2; }
  rel=$(_mk_rel_inside "$mem" "$2") || return 2
  _mk_mem_area_ok "$area" || return 2
  if [ -L "$mem/$rel" ] || [ ! -f "$mem/$rel" ]; then
    echo "memkit: not a regular file: $mem/$rel" >&2
    return 2
  fi
  name="${rel##*/}"
  case "$rel" in */*) dir="${rel%/*}" ;; *) dir="" ;; esac
  if _mk_mem_structural "$rel" || _mk_set_aside_name "$name"; then
    echo "memkit: not a memory (an index, map.md, .memkit-id or a set-aside copy): $rel" >&2
    return 2
  fi
  [ "$dir" != "$area" ] || { echo "memkit: already in $area: $rel" >&2; return 2; }
  dest="$mem/$area/$name"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    echo "memkit: something is already at $area/$name; nothing moved" >&2
    return 1
  fi
  mkdir -p -- "$mem/$area" || { echo "memkit: could not make the folder $mem/$area" >&2; return 1; }
  mv -n -- "$mem/$rel" "$dest" || { echo "memkit: could not move $mem/$rel" >&2; return 1; }
  if [ -e "$mem/$rel" ] || [ -L "$mem/$rel" ]; then
    echo "memkit: could not move $mem/$rel; nothing moved" >&2
    return 1
  fi
  printf 'moved\t%s\n' "$area/$name"
}

# The CLI name is move-memory.
mk_move_memory() { mk_memory_move "$@"; }

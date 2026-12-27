# Export: packs one project's memory, CLAUDE.md and chats into one .tar.gz.

# _mk_cp <flags> <from> <to>: cp that names the file on failure.
# MK_CP_STOPPED can replace the closing words of the message (import sets it).
_mk_cp() {
  cp "$1" -- "$2" "$3" || { echo "memkit: could not copy $2; ${MK_CP_STOPPED:-export stopped, no pack written}" >&2; return 1; }
}

# _mk_merge_side <from-dir> <to-dir> [put-function]: copies every file; a file already in <to-dir> stays.
# put-function <from> <to> replaces the plain copy (import passes one that writes via a temp name).
_mk_merge_side() {
  local from="$1" to="$2" put="${3:-}" f rel
  mkdir -p -- "$to" || return 1
  while IFS= read -r f; do
    rel="${f#"$from"/}"
    [ -e "$to/$rel" ] && continue
    mkdir -p -- "$(dirname "$to/$rel")" || return 1
    if [ -n "$put" ]; then "$put" "$f" "$to/$rel" || return 1; else _mk_cp -p "$f" "$to/$rel" || return 1; fi
  done <<EOF2
$(find "$from" -type f)
EOF2
  return 0
}

# _mk_chat_stamp <chat-file> <key>: first "<key>":"<value>" in a chat file (version, accountUuid), or empty.
# Export uses it for the manifest; import uses it for this device's own session.
_mk_chat_stamp() {
  [ -f "$1" ] || return 0
  grep -o "\"$2\":\"[^\"]*\"" "$1" | head -n 1 | sed "s/^\"$2\":\"//; s/\"\$//"
}

# _mk_pack_chats <stage> <folder-path> <group> <ref-file> [only-file]
# Copies the chats of one hidden folder into the numbered folder of its group.
# Only <id>.jsonl files and their <id>/ side folders are packed.
# With [only-file], only the chat files whose paths are listed in it (one per line) are packed.
_mk_pack_chats() {
  local stage="$1" src="$2" group="$3" ref="$4" only="${5:-}" n dest f id
  n=$(grep -n -F -x -- "$group" "$stage/.groups" | head -n 1 | cut -d: -f1)
  if [ -z "$n" ]; then
    printf '%s\n' "$group" >> "$stage/.groups"
    n=$(wc -l < "$stage/.groups" | tr -d ' ')
    mkdir -p "$stage/memkit-pack/chats/$n"
    printf '%s\n' "$group" > "$stage/memkit-pack/chats/$n/group.txt"
  fi
  dest="$stage/memkit-pack/chats/$n"
  for f in "$src"/*.jsonl; do
    [ -f "$f" ] || continue
    if [ -n "$ref" ] && [ "$f" -ot "$ref" ]; then
      continue
    fi
    if [ -n "$only" ] && ! grep -Fxq -- "$f" "$only"; then
      continue
    fi
    id="${f##*/}"
    id="${id%.jsonl}"
    # Same session id from two folders: the larger file is packed.
    if [ ! -f "$dest/$id.jsonl" ] || [ "$(wc -c < "$f")" -gt "$(wc -c < "$dest/$id.jsonl")" ]; then
      _mk_cp -p "$f" "$dest/$id.jsonl" || return 1
    fi
    # Side folders of both copies are merged; nothing is dropped.
    if [ -d "$src/$id" ]; then
      _mk_merge_side "$src/$id" "$dest/$id" || return 1
    fi
  done
  return 0
}

# _mk_claim_pack <base>: makes an empty <base>.tar.gz, or <base>.2.tar.gz, <base>.3.tar.gz, ... (the first
# name that is free) and prints its path, so an existing pack is never written over. The name is claimed with
# noclobber, so two exports at once cannot both take it. Fails when the folder cannot be written.
_mk_claim_pack() {
  local p="$1.tar.gz" n=1
  while :; do
    if [ ! -e "$p" ] && [ ! -L "$p" ]; then
      if ( set -C; : > "$p" ) 2>/dev/null; then printf '%s\n' "$p"; return 0; fi
      [ -e "$p" ] || [ -L "$p" ] || return 1
    fi
    n=$((n + 1))
    p="$1.$n.tar.gz"
  done
}

# _mk_export_run <root> <stage> <out> <since> <extras-file> <include-outside: 0|1>
_mk_export_run() {
  local root="$1" stage="$2" out="$3" since="$4" extras="$5" include="$6"
  local proj ref="" pid folder group mode n total=0 pack name stamp mem_files=0 outside=0 foreign=0 cnt
  local newest="" f version="" account="" rows="$stage/.rows" found="$stage/.found" only="$stage/.only"
  proj=$(mk_projects_dir)

  if [ -n "$since" ]; then
    ref="$stage/.since"
    : > "$ref"
    touch -t "$(printf '%s' "$since" | tr -d '-')0000" "$ref" || return 2
  fi

  pid=$(mk_project_id "$root") || { echo "memkit: could not read or write the project id; export stopped" >&2; return 1; }
  mkdir -p "$stage/memkit-pack"
  : > "$stage/.groups"

  if [ -d "$root/.claude/memory" ]; then
    mkdir -p "$stage/memkit-pack/memory"
    _mk_cp -pR "$root/.claude/memory/." "$stage/memkit-pack/memory/" || return 1
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      echo "memkit: skipped a symbolic link in the memory folder: ${f#"$stage/memkit-pack/memory/"}" >&2
      rm -f -- "$f"
    done <<EOF3
$(find "$stage/memkit-pack/memory" -type l)
EOF3
    mem_files=$(find "$stage/memkit-pack/memory" -type f | wc -l | tr -d ' ')
  fi
  if [ -f "$root/CLAUDE.md" ]; then _mk_cp -p "$root/CLAUDE.md" "$stage/memkit-pack/CLAUDE.md" || return 1; fi

  # Rows: "all" folders first, then --extra folders, then "part" folders, so a folder the user
  # names with --extra is packed whole even when discovery calls it "part".
  mk_discover_chats "$root" > "$found" || { echo "memkit: could not list the chat folders; export stopped" >&2; return 1; }
  {
    while IFS="$MK_TAB" read -r group folder mode; do
      [ "$mode" = part ] || printf '%s\t%s\tall\n' "$group" "$folder"
    done < "$found"
    cat "$extras"
    while IFS="$MK_TAB" read -r group folder mode; do
      [ "$mode" != part ] || printf '%s\t%s\tpart\n' "$group" "$folder"
    done < "$found"
  } > "$rows" || { echo "memkit: could not list the chat folders; export stopped" >&2; return 1; }
  local seen="" named="" kinds="$stage/.kinds" kind lost
  while IFS="$MK_TAB" read -r group folder mode; do
    [ -n "$folder" ] && named="$named$MK_TAB$folder$MK_TAB"
  done < "$extras"
  while IFS="$MK_TAB" read -r group folder mode; do
    [ -n "$folder" ] || continue
    [ -d "$proj/$folder" ] || { echo "memkit: chat folder not found: $folder" >&2; continue; }
    case "$seen" in *"$MK_TAB$folder$MK_TAB"*) continue ;; esac
    seen="$seen$MK_TAB$folder$MK_TAB"
    case "$named" in
      *"$MK_TAB$folder$MK_TAB"*)
        # Named with --extra: every chat, the user's choice.
        _mk_pack_chats "$stage" "$proj/$folder" "$group" "$ref" || return 1
        continue ;;
    esac
    # Each chat is own (packed), outside (packed only with --include-outside) or foreign (never packed).
    _mk_folder_files "$root" "$proj/$folder" "$mode" > "$kinds"
    cnt=$(grep -c "^outside$MK_TAB" "$kinds" | tr -d ' ')
    lost=$(grep -c "^foreign$MK_TAB" "$kinds" | tr -d ' ')
    outside=$((outside + cnt))
    foreign=$((foreign + lost))
    if [ "$mode" = all ] && [ "$cnt" -eq 0 ] && [ "$lost" -eq 0 ]; then
      _mk_pack_chats "$stage" "$proj/$folder" "$group" "$ref" || return 1
      continue
    fi
    : > "$only"
    while IFS="$MK_TAB" read -r kind f; do
      case "$kind" in
        own) printf '%s\n' "$f" >> "$only" ;;
        outside) [ "$include" != 1 ] || printf '%s\n' "$f" >> "$only" ;;
      esac
    done < "$kinds"
    [ -s "$only" ] || continue
    _mk_pack_chats "$stage" "$proj/$folder" "$group" "$ref" "$only" || return 1
  done < "$rows"

  for f in "$stage"/memkit-pack/chats/*/*.jsonl; do
    [ -f "$f" ] || continue
    total=$((total + 1))
    if [ -z "$newest" ] || [ "$f" -nt "$newest" ]; then
      newest="$f"
    fi
  done
  if [ -n "$newest" ]; then
    version=$(_mk_chat_stamp "$newest" version)
    account=$(_mk_chat_stamp "$newest" accountUuid)
  fi

  {
    echo "format=1"
    echo "exported=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "system=$(uname -s)"
    echo "source_root=$root"
    echo "project_id=$pid"
    echo "claude_version=$version"
    echo "account=$account"
  } > "$stage/memkit-pack/manifest.txt"

  name="${root##*/}"
  stamp=$(_mk_stamp)
  mkdir -p -- "$out"
  pack=$(_mk_claim_pack "${out%/}/$name-memkit-$stamp") || {
    echo "memkit: could not write the pack in $out; no pack written" >&2
    return 1
  }
  # Written through stdout, so the pack's path never reaches tar (GNU tar reads "C:..." as a remote host).
  if ! tar -czf - -C "$stage" memkit-pack > "$pack"; then
    rm -f -- "$pack"
    echo "memkit: could not write the pack in $out; no pack written" >&2
    return 1
  fi

  printf 'pack=%s\n' "$pack"
  n=0
  while IFS= read -r group; do
    n=$((n + 1))
    printf 'group=%s\t%s\n' "$group" "$(find "$stage/memkit-pack/chats/$n" -maxdepth 1 -name '*.jsonl' | wc -l | tr -d ' ')"
  done < "$stage/.groups"
  printf 'chats_total=%s\n' "$total"
  printf 'memory_files=%s\n' "$mem_files"
  printf 'outside_chats=%s\n' "$outside"
  if [ "$include" = 1 ]; then echo "outside_included=yes"; else echo "outside_included=no"; fi
  printf 'foreign_chats=%s\n' "$foreign"
  if _mk_in_work_tree "$out"; then echo "pack_in_git=yes"; else echo "pack_in_git=no"; fi
  if [ "$outside" -gt 0 ] && [ "$include" != 1 ]; then
    echo "memkit: $outside chats that were started outside this project but worked in it were left out. Add --include-outside to pack them." >&2
  fi
  if [ "$foreign" -gt 0 ]; then
    echo "memkit: $foreign chats in this project's chat folders were not started in this project and were not brought in by import, so they were left out. To pack a chat folder whole, name it with --extra." >&2
  fi
  echo "This pack holds your Claude account id, your organisation id, and everything pasted into these chats. Keep it on your own devices. Do not share it." >&2
}

# mk_export <root> [--out <dir>] [--since YYYY-MM-DD] [--extra <hidden-folder>[=<group>]]... [--include-outside]
mk_export() {
  local usage="usage: memkit.sh export <root> [--out <dir>] [--since YYYY-MM-DD] [--extra <hidden-folder>[=<group>]]... [--include-outside]"
  [ $# -ge 1 ] || { echo "$usage" >&2; return 2; }
  local root="${1%/}" out="" since="" include=0 extra stage extras rc
  shift
  [ -n "$root" ] || root="/"
  root=$(mk_abs_path "$root")
  stage=$(mktemp -d "${TMPDIR:-/tmp}/memkit-stage.XXXXXX") || return 1
  extras="$stage/.extras"
  : > "$extras"
  while [ $# -gt 0 ]; do
    case "$1" in
      --out) [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }; out="$2"; shift 2 ;;
      --since) [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }; since="$2"; shift 2 ;;
      --include-outside) include=1; shift ;;
      --extra)
        [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }
        extra="$2"
        case "$extra" in
          *=*) printf '%s\t%s\tall\n' "${extra#*=}" "${extra%%=*}" >> "$extras" ;;
          *) printf '.\t%s\tall\n' "$extra" >> "$extras" ;;
        esac
        shift 2 ;;
      *) rm -rf "$stage"; echo "$usage" >&2; return 2 ;;
    esac
  done
  case "$since" in
    "") ;;
    [0-9][0-9][0-9][0-9]-0[1-9]-0[1-9]|[0-9][0-9][0-9][0-9]-0[1-9]-[12][0-9]|[0-9][0-9][0-9][0-9]-0[1-9]-3[01]) ;;
    [0-9][0-9][0-9][0-9]-1[0-2]-0[1-9]|[0-9][0-9][0-9][0-9]-1[0-2]-[12][0-9]|[0-9][0-9][0-9][0-9]-1[0-2]-3[01]) ;;
    *) rm -rf "$stage"; echo "memkit: --since needs a real date like 2026-01-31 (month 01-12, day 01-31)" >&2; return 2 ;;
  esac
  if [ ! -d "$root" ]; then
    rm -rf "$stage"
    echo "memkit: not a folder: $root" >&2
    return 2
  fi
  if _mk_refuse_home "$root"; then
    rm -rf "$stage"
    return 2
  fi
  # --out: "~" and "~/..." mean the home folder; "~name..." (another user's home) is refused, never made as a
  # folder named "~name"; a relative folder is taken from the current one.
  case "$out" in
    "~") out="$HOME" ;;
    "~/"*) out="$HOME/${out#\~/}" ;;
    "~"*) rm -rf "$stage"; echo "memkit: --out may start with ~ only as ~ or ~/ (your home folder); give the full path instead of: $out" >&2; return 2 ;;
  esac
  case "$out" in
    "") out="$(dirname "$root")" ;;
    /*|[A-Za-z]:*) ;;
    *) out="$(pwd)/${out#./}" ;;
  esac
  _mk_export_run "$root" "$stage" "$out" "$since" "$extras" "$include"
  rc=$?
  rm -rf "$stage"
  return $rc
}

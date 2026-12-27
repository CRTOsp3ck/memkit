# Import: unpacks a pack made by mk_export into a project, on this device.
# Chat files are copied byte for byte (file times kept) and never edited.
# A local chat is never overwritten without a copy in the backups folder.

# _mk_u_backup_dir: makes (once) and prints this run's backups folder.
_mk_u_backup_dir() {
  mkdir -p -- "$MK_U_BACKUP" || return 1
  printf '%s\n' "$MK_U_BACKUP"
}

# _mk_u_put <from> <to>: copies with file time to a temp name, then moves into place.
_mk_u_put() {
  local tmp="$2.memkit-tmp"
  _mk_cp -p "$1" "$tmp" || { rm -f -- "$tmp"; return 1; }
  mv -f -- "$tmp" "$2" || { rm -f -- "$tmp"; echo "memkit: could not write $2; $MK_CP_STOPPED" >&2; return 1; }
}

# _mk_u_prefix_of <small> <big>: succeeds when <small> is the first bytes of <big>.
_mk_u_prefix_of() {
  head -c "$(wc -c < "$1" | tr -d ' ')" "$2" | cmp -s -- - "$1"
}

# _mk_u_cleanup_period: days from settings.json (read as user-setting reads it), default 30.
_mk_u_cleanup_period() {
  local n
  n=$(_mk_json_value "$(_mk_config_dir)/settings.json" cleanupPeriodDays)
  case "$n" in ""|*[!0-9]*) n=30 ;; esac
  printf '%s\n' "$n"
}

# _mk_u_chat <incoming file> <incoming side dir> <dest folder> <conflict dir>
# Sets MK_U_WROTE to 1 when it wrote the chat into <dest folder> (added or replaced), else 0.
_mk_u_chat() {
  local in="$1" inside="$2" destdir="$3" cdir="$4" id dest bk bf
  MK_U_WROTE=0
  id="${in##*/}"
  id="${id%.jsonl}"
  dest="$destdir/$id.jsonl"
  if [ ! -e "$dest" ]; then
    _mk_u_put "$in" "$dest" || return 1
    MK_U_ADDED=$((MK_U_ADDED + 1))
    MK_U_WROTE=1
    if [ -n "$(find "$dest" -prune -mtime +"$MK_U_PERIOD")" ]; then MK_U_RISK=$((MK_U_RISK + 1)); fi
  elif cmp -s -- "$in" "$dest"; then
    MK_U_SKIPPED=$((MK_U_SKIPPED + 1))
  elif [ "$(wc -c < "$in")" -gt "$(wc -c < "$dest")" ] && _mk_u_prefix_of "$dest" "$in"; then
    bk=$(_mk_u_backup_dir) || { echo "memkit: could not make the backups folder; $MK_CP_STOPPED" >&2; return 1; }
    mkdir -p -- "$bk/${destdir##*/}" || return 1
    bf=$(_mk_free_path "$bk/${destdir##*/}/$id.jsonl")
    _mk_cp -p "$dest" "$bf" || return 1
    MK_U_BACKED=1
    _mk_u_put "$in" "$dest" || return 1
    MK_U_REPLACED=$((MK_U_REPLACED + 1))
    MK_U_WROTE=1
  elif [ "$(wc -c < "$dest")" -gt "$(wc -c < "$in")" ] && _mk_u_prefix_of "$in" "$dest"; then
    MK_U_SKIPPED=$((MK_U_SKIPPED + 1))
  else
    mkdir -p -- "$cdir" || return 1
    _mk_cp -p "$in" "$cdir/$id.jsonl" || return 1
    [ -d "$inside" ] && { _mk_merge_side "$inside" "$cdir/$id" _mk_u_put || return 1; }
    MK_U_CONFLICT=$((MK_U_CONFLICT + 1))
    return 0
  fi
  [ -d "$inside" ] && { _mk_merge_side "$inside" "$destdir/$id" _mk_u_put || return 1; }
  return 0
}

# _mk_u_map <maps> <group>: prints the target of a --group-map entry, if any.
_mk_u_map() {
  local line
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    if [ "${line%%=*}" = "$2" ]; then printf '%s\n' "${line#*=}"; return 0; fi
  done <<EOF2
$1
EOF2
  return 1
}

# _mk_u_disk_name <hidden-folder>: the name as it is spelt on disk, when a folder in the projects folder is
# the same folder under another letter case (a file system that ignores case); else the name unchanged.
_mk_u_disk_name() {
  local proj c
  proj=$(mk_projects_dir)
  if [ -d "$proj/$1" ]; then
    for c in "$proj"/*/; do
      c="${c%/}"
      if [ "$c" -ef "$proj/$1" ]; then printf '%s\n' "${c##*/}"; return 0; fi
    done
  fi
  printf '%s\n' "$1"
}

# _mk_u_started_here <root>: names of the hidden folders that hold a chat whose first stamp is the root itself
# (a chat started in the root), one per line.
_mk_u_started_here() {
  local root="$1" proj d raw
  proj=$(mk_projects_dir)
  for d in "$proj"/*/; do
    d="${d%/}"
    [ -d "$d" ] || continue
    while IFS= read -r raw; do
      [ -n "$raw" ] || continue
      _mk_stamp_into "$raw"
      if _mk_inside_into "$root" "$MK_R" && [ "$MK_R" = "." ]; then
        printf '%s\n' "${d##*/}"
        break
      fi
    done <<EOF2
$(_mk_first_stamps_dir "$d" | cut -f 2- | LC_ALL=C sort -u)
EOF2
  done
  return 0
}

# _mk_u_root_folder <root> <session-id>: hidden folder name of the root group, or exit-4 message.
# With a session id, that session must have been started in the root (its first stamp is the root).
# Without one: the one hidden folder that holds a chat started in the root; with none, the folder named by the
# rule (mk_slug), if it exists; with several, the one named by the rule, else none (exit 4, naming them).
_mk_u_root_folder() {
  local root="$1" sid="$2" f="" cands c slug n=0 proj
  proj=$(mk_projects_dir)
  if [ -n "$sid" ]; then
    f=$(mk_find_session_dir "$sid")
    if [ -n "$f" ] && ! _mk_started_in "$root" "$proj/$f/$sid.jsonl"; then
      echo "This session was not started in $root. Start Claude Code in $root and run the import again." >&2
      return 4
    fi
  else
    slug=$(mk_slug "$root")
    cands=$(_mk_u_started_here "$root")
    [ -z "$cands" ] || n=$(printf '%s\n' "$cands" | wc -l | tr -d ' ')
    if [ "$n" -eq 1 ]; then
      f=$(_mk_u_disk_name "$cands")
    elif [ "$n" -eq 0 ]; then
      [ -d "$proj/$slug" ] && f=$(_mk_u_disk_name "$slug")
    else
      while IFS= read -r c; do
        if [ "$c" = "$slug" ] || { [ -d "$proj/$slug" ] && [ "$proj/$c" -ef "$proj/$slug" ]; }; then f="$c"; break; fi
      done <<EOF2
$cands
EOF2
      if [ -z "$f" ]; then
        echo "Several of Claude Code's chat folders hold chats started in $root: $(printf '%s\n' "$cands" | tr '\n' ',' | sed 's/,$//; s/,/, /g'). Import cannot tell which one is this project's, so nothing was imported. Run it again with --session-id and the id of a chat started in $root (its file name in the right folder, without .jsonl)." >&2
        return 4
      fi
    fi
  fi
  if [ -z "$f" ]; then
    echo "Cannot find this project's chat folder. Start Claude once in $root, exit, and run the import again." >&2
    return 4
  fi
  printf '%s\n' "$f"
}

# _mk_u_claude_md <unpacked> <root>: sets MK_U_CLAUDE to copied|same|incoming|absent and, for incoming,
# MK_U_CLAUDE_IN to the set-aside copy's name. A set-aside copy is never written over. The names
# CLAUDE.md.incoming, CLAUDE.md.2.incoming, CLAUDE.md.3.incoming, ... are tried in turn: one that already holds
# exactly the incoming file is named and nothing is written; else the first free name gets the incoming file.
_mk_u_claude_md() {
  local in="$1/memkit-pack/CLAUDE.md" out="$2/CLAUDE.md" n=1 name
  MK_U_CLAUDE="" MK_U_CLAUDE_IN=""
  if [ ! -f "$in" ]; then MK_U_CLAUDE=absent
  elif [ ! -e "$out" ]; then _mk_u_put "$in" "$out" || return 1; MK_U_CLAUDE=copied
  elif cmp -s -- "$in" "$out"; then MK_U_CLAUDE=same
  else
    name="CLAUDE.md.incoming"
    while [ -e "$2/$name" ] || [ -L "$2/$name" ]; do
      if cmp -s -- "$in" "$2/$name"; then MK_U_CLAUDE=incoming MK_U_CLAUDE_IN="$name"; return 0; fi
      n=$((n + 1))
      name="CLAUDE.md.$n.incoming"
    done
    _mk_u_put "$in" "$2/$name" || return 1
    MK_U_CLAUDE=incoming MK_U_CLAUDE_IN="$name"
  fi
  return 0
}

# _mk_u_groups <unpacked> <root> <root-folder> <pack> <maps>: imports every chat group.
_mk_u_groups() {
  local un="$1" root="$2" rootf="$3" pack="$4" maps="$5" proj g n gdir target dest f cdir base cid
  proj=$(mk_projects_dir)
  base="${pack%.tar.gz}-conflicts"
  MK_U_PENDING="" MK_U_SKIPPED_GROUPS=""
  for gdir in "$un"/memkit-pack/chats/*/; do
    [ -f "${gdir}group.txt" ] || continue
    g=$(head -n 1 "${gdir}group.txt")
    n="${gdir%/}"
    n="${n##*/}"
    if target=$(_mk_u_map "$maps" "$g"); then
      if [ "$target" = skip ]; then MK_U_SKIPPED_GROUPS="${MK_U_SKIPPED_GROUPS:+$MK_U_SKIPPED_GROUPS,}$g"; continue; fi
    elif [ "$g" = "." ] || [ -d "$root/$g" ]; then
      target="$g"
    else
      MK_U_PENDING="${MK_U_PENDING:+$MK_U_PENDING,}$g"
      continue
    fi
    if [ "$target" = "." ]; then dest="$rootf"; else dest="$rootf-$(mk_slug "$target")"; fi
    dest=$(_mk_u_disk_name "$dest")
    mkdir -p -- "$proj/$dest" || return 1
    cdir="$base/$n"
    for f in "${gdir}"*.jsonl; do
      [ -f "$f" ] || continue
      _mk_u_chat "$f" "${f%.jsonl}" "$proj/$dest" "$cdir" || return 1
      # Each chat written here is recorded by id, so export knows it as the project's own.
      if [ "$MK_U_WROTE" = 1 ]; then
        cid="${f##*/}"
        mk_record_add "$root" imported-chat "${cid%.jsonl}" || return 1
      fi
    done
    mk_record_add "$root" chats "$target" "$dest" imported
  done
  return 0
}

# _mk_u_key <text> <key>: value of a key=value line, or empty.
_mk_u_key() {
  printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -n 1
}

# _mk_import_run <pack> <root> <un> <session-id> <maps> <other-ok>
_mk_import_run() {
  local pack="$1" root="$2" un="$3" sid="$4" maps="$5" other_ok="$6"
  local manifest="$un/memkit-pack/manifest.txt" pid local_id="" rootf memout k v own=""
  local mem_added mem_same mem_in mem_amb
  MK_U_ADDED=0 MK_U_SKIPPED=0 MK_U_REPLACED=0 MK_U_CONFLICT=0 MK_U_RISK=0 MK_U_BACKED=0
  MK_U_BACKUP="$root/.claude/memkit-backups/$(_mk_stamp)"
  MK_U_PERIOD=$(_mk_u_cleanup_period)

  # The chat folder comes first: nothing is written when this is not the project's own folder.
  rootf=$(_mk_u_root_folder "$root" "$sid") || return $?

  pid=$(_mk_u_key "$(cat "$manifest")" project_id)
  if [ -s "$root/.claude/memory/.memkit-id" ] || [ -n "$(mk_record_list "$root" id)" ]; then
    local_id=$(mk_project_id "$root") || return 1
    if [ "$local_id" != "$pid" ] && [ "$other_ok" != 1 ]; then
      echo "memkit: this pack is from a different project. Run the import again with --other-project-ok if you are sure." >&2
      printf 'source_root=%s\n' "$(_mk_u_key "$(cat "$manifest")" source_root)"
      return 3
    fi
  fi

  [ -n "$local_id" ] || [ -z "$pid" ] || mk_record_add "$root" id "$pid" || return 1

  _mk_u_groups "$un" "$root" "$rootf" "$pack" "$maps" || return 1
  _mk_u_claude_md "$un" "$root" || return 1

  mem_added=0 mem_same=0 mem_in=0 mem_amb=0
  if [ -d "$un/memkit-pack/memory" ]; then
    # mk_memory_merge copies a memory folder that is already there into the backups folder first.
    [ ! -d "$root/.claude/memory" ] || MK_U_BACKED=1
    memout=$(mk_memory_merge "$un/memkit-pack/memory" "$root/.claude/memory" "$MK_U_BACKUP") || return 1
    for k in memory_added memory_same memory_incoming memory_ambiguous; do
      v=$(_mk_u_key "$memout" "$k")
      case "$k" in
        memory_added) mem_added="${v:-0}" ;; memory_same) mem_same="${v:-0}" ;;
        memory_incoming) mem_in="${v:-0}" ;; memory_ambiguous) mem_amb="${v:-0}" ;;
      esac
    done
  fi

  printf 'chats_added=%s\nchats_skipped=%s\nchats_replaced=%s\nchats_conflict=%s\n' \
    "$MK_U_ADDED" "$MK_U_SKIPPED" "$MK_U_REPLACED" "$MK_U_CONFLICT"
  printf 'memory_added=%s\nmemory_same=%s\nmemory_incoming=%s\nmemory_ambiguous=%s\n' \
    "$mem_added" "$mem_same" "$mem_in" "$mem_amb"
  printf 'claude_md=%s\nclaude_md_incoming=%s\npending_groups=%s\nskipped_groups=%s\ncleanup_risk=%s\ncleanup_period=%s\n' \
    "$MK_U_CLAUDE" "$MK_U_CLAUDE_IN" "$MK_U_PENDING" "$MK_U_SKIPPED_GROUPS" "$MK_U_RISK" "$MK_U_PERIOD"
  if [ "$MK_U_BACKED" = 1 ]; then printf 'backup_dir=%s\n' "$MK_U_BACKUP"; else echo "backup_dir="; fi
  printf 'pack_claude_version=%s\npack_account=%s\n' \
    "$(_mk_u_key "$(cat "$manifest")" claude_version)" "$(_mk_u_key "$(cat "$manifest")" account)"
  [ -z "$sid" ] || own="$(mk_projects_dir)/$rootf/$sid.jsonl"
  printf 'local_claude_version=%s\nlocal_account=%s\n' \
    "$(_mk_chat_stamp "$own" version)" "$(_mk_chat_stamp "$own" accountUuid)"
}

# mk_import <pack> <root> [--session-id <id>] [--group-map <group>=<target>|<group>=skip]... [--other-project-ok]
mk_import() {
  local usage="usage: memkit.sh import <pack> <root> [--session-id <id>] [--group-map <group>=<target-group>|<group>=skip]... [--other-project-ok]"
  local MK_CP_STOPPED="import stopped; chats already copied stay, run it again to carry on"
  [ $# -ge 2 ] || { echo "$usage" >&2; return 2; }
  local pack="$1" root="${2%/}" sid="" maps="" other_ok=0 un rc terr
  shift 2
  while [ $# -gt 0 ]; do
    case "$1" in
      --session-id) [ $# -ge 2 ] || { echo "$usage" >&2; return 2; }; sid="$2"; shift 2 ;;
      --group-map)
        [ $# -ge 2 ] || { echo "$usage" >&2; return 2; }
        case "$2" in *=?*) ;; *) echo "$usage" >&2; return 2 ;; esac
        maps="$maps$2
"
        shift 2 ;;
      --other-project-ok) other_ok=1; shift ;;
      *) echo "$usage" >&2; return 2 ;;
    esac
  done
  [ -n "$root" ] || root="/"
  root=$(mk_abs_path "$root")
  [ -d "$root" ] || { echo "memkit: not a folder: $root" >&2; return 2; }
  _mk_refuse_home "$root" && return 2
  [ -f "$pack" ] || { echo "memkit: pack not found: $pack" >&2; return 2; }
  case "$pack" in /*|[A-Za-z]:*) ;; *) pack="$(cd -- "$(dirname -- "$pack")" && pwd)/${pack##*/}" ;; esac
  # Every member must be a plain relative path: none absolute (/x, C:x) and no ".." part. Checked before anything
  # is unpacked, so no tar can write outside the unpack folder.
  if ! terr=$(tar -tzf - < "$pack" 2>&1); then
    [ -z "$terr" ] || printf '%s\n' "$terr" >&2
    echo "memkit: this is not a memkit pack, or it cannot be read: $pack" >&2
    return 2
  fi
  if printf '%s\n' "$terr" | grep -Eq '^/|^[A-Za-z]:|^\\|(^|/)\.\.(/|$)'; then
    echo "memkit: this pack holds an unsafe path (absolute, or with a .. part), so it was not imported: $pack" >&2
    return 2
  fi
  un=$(mktemp -d "${TMPDIR:-/tmp}/memkit-unpack.XXXXXX") || return 1
  # Read through stdin, so the pack's path never reaches tar (GNU tar reads "C:..." as a remote host).
  # When tar fails, its own message is shown first.
  if ! terr=$(tar -xzf - -C "$un" < "$pack" 2>&1 >/dev/null); then
    rm -rf "$un"
    [ -z "$terr" ] || printf '%s\n' "$terr" >&2
    echo "memkit: this is not a memkit pack, or it cannot be read: $pack" >&2
    return 2
  fi
  if [ ! -f "$un/memkit-pack/manifest.txt" ]; then
    rm -rf "$un"
    echo "memkit: this is not a memkit pack, or it cannot be read: $pack" >&2
    return 2
  fi
  if [ -n "$(find "$un" -type l)" ]; then
    rm -rf "$un"
    echo "memkit: this pack holds a symbolic link, so it was not imported: $pack" >&2
    return 2
  fi
  _mk_import_run "$pack" "$root" "$un" "$sid" "$maps" "$other_ok"
  rc=$?
  rm -rf "$un"
  return $rc
}

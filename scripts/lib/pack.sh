# Export: packs one project's memory, CLAUDE.md and chats into one .tar.gz.

# _mk_pack_chats <stage> <folder-path> <group> <ref-file>
# Copies the chats of one hidden folder into the numbered folder of its group.
# Only <id>.jsonl files and their <id>/ side folders are packed.
_mk_pack_chats() {
  local stage="$1" src="$2" group="$3" ref="$4" n dest f id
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
    id="${f##*/}"
    id="${id%.jsonl}"
    if [ -f "$dest/$id.jsonl" ]; then
      # Same session id from two folders: keep the larger file.
      [ "$(wc -c < "$f")" -gt "$(wc -c < "$dest/$id.jsonl")" ] || continue
      rm -rf -- "$dest/$id.jsonl" "$dest/$id"
    fi
    cp -p -- "$f" "$dest/$id.jsonl"
    if [ -d "$src/$id" ]; then
      cp -pR -- "$src/$id" "$dest/$id"
    fi
  done
}

# _mk_export_run <root> <stage> <out> <since> <extras-file>
_mk_export_run() {
  local root="$1" stage="$2" out="$3" since="$4" extras="$5"
  local proj ref="" pid folder group n total=0 pack name stamp mem_files=0
  local newest="" f version="" account="" rows="$stage/.rows"
  proj=$(mk_projects_dir)

  if [ -n "$since" ]; then
    ref="$stage/.since"
    : > "$ref"
    touch -t "$(printf '%s' "$since" | tr -d '-')0000" "$ref" || return 2
  fi

  pid=$(mk_project_id "$root")
  mkdir -p "$stage/memkit-pack"
  : > "$stage/.groups"

  if [ -d "$root/.claude/memory" ]; then
    mkdir -p "$stage/memkit-pack/memory"
    cp -pR -- "$root/.claude/memory/." "$stage/memkit-pack/memory/"
    mem_files=$(find "$root/.claude/memory" -type f | wc -l | tr -d ' ')
  fi
  [ -f "$root/CLAUDE.md" ] && cp -p -- "$root/CLAUDE.md" "$stage/memkit-pack/CLAUDE.md"

  { mk_discover_chats "$root"; cat "$extras"; } > "$rows"
  local seen=""
  while IFS="$MK_TAB" read -r group folder; do
    [ -n "$folder" ] || continue
    [ -d "$proj/$folder" ] || { echo "memkit: chat folder not found: $folder" >&2; continue; }
    case "$seen" in *"$MK_TAB$folder$MK_TAB"*) continue ;; esac
    seen="$seen$MK_TAB$folder$MK_TAB"
    _mk_pack_chats "$stage" "$proj/$folder" "$group" "$ref"
  done < "$rows"

  for f in "$stage"/memkit-pack/chats/*/*.jsonl; do
    [ -f "$f" ] || continue
    total=$((total + 1))
    if [ -z "$newest" ] || [ "$f" -nt "$newest" ]; then
      newest="$f"
    fi
  done
  if [ -n "$newest" ]; then
    version=$(grep -o '"version":"[^"]*"' "$newest" | head -n 1 | sed 's/^"version":"//; s/"$//')
    account=$(grep -o '"accountUuid":"[^"]*"' "$newest" | head -n 1 | sed 's/^"accountUuid":"//; s/"$//')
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
  stamp=$(date +%Y%m%d-%H%M%S)
  mkdir -p -- "$out"
  pack="${out%/}/$name-memkit-$stamp.tar.gz"
  tar -czf "$pack" -C "$stage" memkit-pack || return 1

  printf 'pack=%s\n' "$pack"
  n=0
  while IFS= read -r group; do
    n=$((n + 1))
    printf 'group=%s\t%s\n' "$group" "$(find "$stage/memkit-pack/chats/$n" -maxdepth 1 -name '*.jsonl' | wc -l | tr -d ' ')"
  done < "$stage/.groups"
  printf 'chats_total=%s\n' "$total"
  printf 'memory_files=%s\n' "$mem_files"
  echo "This pack holds your Claude account id, your organisation id, and everything pasted into these chats. Keep it on your own devices. Do not share it." >&2
}

# mk_export <root> [--out <dir>] [--since YYYY-MM-DD] [--extra <hidden-folder>[=<group>]]...
mk_export() {
  local usage="usage: memkit.sh export <root> [--out <dir>] [--since YYYY-MM-DD] [--extra <hidden-folder>[=<group>]]..."
  [ $# -ge 1 ] || { echo "$usage" >&2; return 2; }
  local root="${1%/}" out="" since="" extra stage extras rc
  shift
  [ -n "$root" ] || root="/"
  stage=$(mktemp -d "${TMPDIR:-/tmp}/memkit-stage.XXXXXX") || return 1
  extras="$stage/.extras"
  : > "$extras"
  while [ $# -gt 0 ]; do
    case "$1" in
      --out) [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }; out="$2"; shift 2 ;;
      --since) [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }; since="$2"; shift 2 ;;
      --extra)
        [ $# -ge 2 ] || { rm -rf "$stage"; echo "$usage" >&2; return 2; }
        extra="$2"
        case "$extra" in
          *=*) printf '%s\t%s\n' "${extra#*=}" "${extra%%=*}" >> "$extras" ;;
          *) printf '.\t%s\n' "$extra" >> "$extras" ;;
        esac
        shift 2 ;;
      *) rm -rf "$stage"; echo "$usage" >&2; return 2 ;;
    esac
  done
  case "$since" in
    "") ;;
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *) rm -rf "$stage"; echo "memkit: --since needs a date like 2026-01-31" >&2; return 2 ;;
  esac
  if [ ! -d "$root" ]; then
    rm -rf "$stage"
    echo "memkit: not a folder: $root" >&2
    return 2
  fi
  [ -n "$out" ] || out="$(dirname "$root")"
  _mk_export_run "$root" "$stage" "$out" "$since" "$extras"
  rc=$?
  rm -rf "$stage"
  return $rc
}

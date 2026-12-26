#!/bin/bash
# memkit entry point: memkit.sh <kebab-name> [args...] runs mk_<snake_name>.
MK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for f in "$MK_DIR"/lib/*.sh; do
  [ -f "$f" ] && . "$f"
done

usage() {
  echo "usage: memkit.sh <command> [args...]" >&2
  return 2
}

[ $# -ge 1 ] || { usage; exit 2; }
cmd="$1"
shift
fn="mk_$(printf '%s' "$cmd" | tr '-' '_')"
if [ "$(type -t "$fn")" = "function" ]; then
  "$fn" "$@"
  exit $?
fi
echo "memkit: unknown command: $cmd" >&2
usage
exit 2

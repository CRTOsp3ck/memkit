#!/bin/bash
# memkit entry point: memkit.sh <kebab-name> [args...] runs mk_<snake_name>, for the public commands below only.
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
# The public commands: those the four skills, the README and the command-line tests use. Every other mk_*
# function is internal: reachable only by sourcing the libraries, never through this script.
case "$cmd" in
  add-area|backup|check-drift|child-repos|discover|export|find-root|git-exclude|hidden-memory|hidden-memory-todo|\
  import|init-memory|mark-reviewed|mark-sorted|memory-find|move-memory|outside-chats|project-id|projects-dir|\
  resolve-incoming|review-list|show|user-setting)
    fn="mk_$(printf '%s' "$cmd" | tr '-' '_')"
    if [ "$(type -t "$fn")" = "function" ]; then
      "$fn" "$@"
      exit $?
    fi ;;
esac
echo "memkit: unknown command: $cmd" >&2
usage
exit 2

#!/bin/bash
# Runs every test_* function in tests/test_*.sh, each in its own subshell.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT

# Safety: no test may touch the real ~/.claude.
MK_RUN_TMP="$(mktemp -d "${TMPDIR:-/tmp}/memkit-run.XXXXXX")"
export MK_RUN_TMP
trap 'rm -rf "$MK_RUN_TMP"' EXIT
export HOME="$MK_RUN_TMP/home"
export CLAUDE_CONFIG_DIR="$MK_RUN_TMP/config"
mkdir -p "$HOME" "$CLAUDE_CONFIG_DIR"

for f in "$ROOT"/scripts/lib/*.sh "$ROOT"/tests/lib/*.sh "$ROOT"/tests/test_*.sh; do
  [ -f "$f" ] && . "$f"
done

pass=0
failed=0
for name in $(declare -F | awk '{print $3}' | grep '^test_'); do
  MK_FAIL_FLAG="$MK_RUN_TMP/flag.$name"
  export MK_FAIL_FLAG
  rm -f "$MK_FAIL_FLAG"
  ( "$name" )
  status=$?
  if [ "$status" -eq 0 ] && [ ! -e "$MK_FAIL_FLAG" ]; then
    echo "ok $name"
    pass=$((pass + 1))
  else
    echo "FAIL $name"
    failed=$((failed + 1))
  fi
done

echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]

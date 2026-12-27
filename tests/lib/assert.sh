# Test assertions. A failure writes a flag file that run.sh checks after each test.

fail() {
  echo "  $*" >&2
  [ -n "${MK_FAIL_FLAG:-}" ] && : > "$MK_FAIL_FLAG"
  return 1
}

assert_eq() {
  if [ "$1" != "$2" ]; then
    fail "expected: [$1]  got: [$2]"
  fi
}

# assert_exit <code> <command> [args...]
assert_exit() {
  local want="$1" got
  shift
  ( "$@" ) >/dev/null 2>&1
  got=$?
  if [ "$got" != "$want" ]; then
    fail "expected exit $want, got $got: $*"
  fi
}

# assert_contains <haystack> <needle>
assert_contains() {
  case "$1" in
    *"$2"*) ;;
    *) fail "expected to contain: [$2]  got: [$1]" ;;
  esac
}

# assert_file <path>: fails when the path does not exist.
assert_file() {
  [ -e "$1" ] || fail "expected to exist: [$1]"
}

# assert_no_file <path>: fails when the path exists.
assert_no_file() {
  [ ! -e "$1" ] || fail "expected not to exist: [$1]"
}

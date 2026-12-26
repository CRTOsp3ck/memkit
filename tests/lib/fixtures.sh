# Test fixtures. Everything lives under a temp folder; the real ~/.claude is never used.

fx_new() {
  FX="$(mktemp -d "${MK_RUN_TMP:-${TMPDIR:-/tmp}}/fx.XXXXXX")"
  export FX
  export HOME="$FX/home"
  export CLAUDE_CONFIG_DIR="$FX/config"
  mkdir -p "$HOME" "$CLAUDE_CONFIG_DIR"
}

# fx_project <name> [child ...]: makes $HOME/<name>, each child a git repo. Prints the path.
fx_project() {
  local name="$1" c
  shift
  mkdir -p "$HOME/$name"
  for c in "$@"; do
    mkdir -p "$HOME/$name/$c"
    git init -q "$HOME/$name/$c"
  done
  printf '%s\n' "$HOME/$name"
}

# fx_chat <launch-cwd> <session-id> [records=3] [stamp-cwd=<launch-cwd>]
fx_chat() {
  local cwd="$1" id="$2" n="${3:-3}" stamp="${4:-$1}" dir i
  dir="$(mk_projects_dir)/$(mk_slug "$cwd")"
  mkdir -p "$dir"
  : > "$dir/$id.jsonl"
  for ((i = 1; i <= n; i++)); do
    printf '{"type":"user","cwd":"%s","sessionId":"%s","version":"2.1.358","accountUuid":"acct-test","n":%d}\n' \
      "$stamp" "$id" "$i" >> "$dir/$id.jsonl"
  done
}

# fx_side <launch-cwd> <session-id>: adds <session-id>/subagents/a.jsonl
fx_side() {
  local dir="$(mk_projects_dir)/$(mk_slug "$1")/$2/subagents"
  mkdir -p "$dir"
  printf '{"type":"user","sessionId":"%s"}\n' "$2" > "$dir/a.jsonl"
}

# fx_memory <root> <area> <name> [body]
fx_memory() {
  local dir="$1/.claude/memory/$2"
  mkdir -p "$dir"
  printf -- '---\nname: %s\ndescription: %s\n---\n%s\n' "$3" "$3" "${4:-Body of $3}" > "$dir/$3.md"
  printf -- '- [%s](%s.md)\n' "$3" "$3" >> "$dir/INDEX.md"
}

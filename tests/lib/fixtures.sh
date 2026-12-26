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

# fx_chat_moved <launch-cwd> <session-id> <later-cwd>: a chat started in <launch-cwd> (its first stamps)
# that later worked in <later-cwd> (a last record stamped with it).
fx_chat_moved() {
  fx_chat "$1" "$2" 2
  printf '{"type":"user","cwd":"%s","sessionId":"%s"}\n' "$3" "$2" >> "$(mk_projects_dir)/$(mk_slug "$1")/$2.jsonl"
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

# Source helpers: build a project in its own fake home, export it, keep the pack.
# The keep folder lives under $MK_RUN_TMP, so fx_new does not remove it and run.sh does.
_src_build() {
  fx_new; local r k s1
  r=$(fx_project ws repo); fx_chat "$r" s1; fx_side "$r" s1; fx_chat "$r/repo" s2
  fx_memory "$r" promo recon; echo "# notes" > "$r/CLAUDE.md"
  s1="$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"
  [ -z "$1" ] || touch -t "$1" "$s1"
  k=$(mktemp -d "$MK_RUN_TMP/keep.XXXXXX")
  PACK=$(mk_export "$r" --out "$k" 2>/dev/null | sed -n 's/^pack=//p')
  SRC_S1_COPY="$k/s1.copy"; cp -p "$s1" "$SRC_S1_COPY"
}
src() { _src_build ""; }
src_with_old_chat() { _src_build 202001010000; }
src_empty() { fx_new; local r k; r=$(fx_project bare); k=$(mktemp -d "$MK_RUN_TMP/keep.XXXXXX")
              PACK=$(mk_export "$r" --out "$k" 2>/dev/null | sed -n 's/^pack=//p'); }

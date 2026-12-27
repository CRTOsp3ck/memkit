# Tests for gitx.sh. Repos are made inside the temp folder.

_gx_repo() { fx_new; g="$FX/repo"; mkdir -p "$g"; git init -q "$g"; }

test_exclude_adds_once() { _gx_repo
                         out=$(mk_git_exclude "$g" ".claude/settings.local.json")
                         assert_eq "added	.claude/settings.local.json" "$out"
                         out=$(mk_git_exclude "$g" ".claude/settings.local.json")
                         assert_eq "already	.claude/settings.local.json" "$out"
                         assert_eq 1 "$(grep -c -F -x '.claude/settings.local.json' "$g/.git/info/exclude")"; }
test_exclude_respects_gitignore() { _gx_repo; echo ".claude/" > "$g/.gitignore"; before=$(cat "$g/.git/info/exclude" 2>/dev/null)
                         out=$(mk_git_exclude "$g" ".claude/settings.local.json")
                         assert_eq "already	.claude/settings.local.json" "$out"
                         assert_eq "$before" "$(cat "$g/.git/info/exclude" 2>/dev/null)"
                         assert_eq ".claude/" "$(cat "$g/.gitignore")"; }
test_exclude_several_patterns() { _gx_repo
                         out=$(mk_git_exclude "$g" one.txt two.txt)
                         assert_eq "added	one.txt
added	two.txt" "$out"
                         assert_eq 1 "$(grep -c -F -x two.txt "$g/.git/info/exclude")"; }
test_exclude_adds_after_file_without_final_newline() { _gx_repo; printf 'keep-me' >> "$g/.git/info/exclude"
                         mk_git_exclude "$g" one.txt >/dev/null
                         assert_eq 1 "$(grep -c -F -x keep-me "$g/.git/info/exclude")"
                         assert_eq 1 "$(grep -c -F -x one.txt "$g/.git/info/exclude")"; }
test_exclude_not_a_repo() { fx_new; mkdir -p "$FX/plain"; assert_exit 1 mk_git_exclude "$FX/plain" x; }
test_exclude_usage()    { fx_new; assert_exit 2 mk_git_exclude; assert_exit 2 mk_git_exclude "$FX"; }

# Task 13 (F2): a project two levels inside a larger git repo (mono/packages/game).
_mono() { fx_new; mono="$FX/mono"; mkdir -p "$mono/packages/game/src"; git init -q "$mono"; echo x > "$mono/top.txt"; echo y > "$mono/packages/game/src/a.txt"
          g="$mono/packages/game"; }
test_child_repos_root_inside_larger_repo() { _mono; assert_eq "." "$(mk_child_repos "$g")"
                         assert_eq "." "$(bash "$ROOT/scripts/memkit.sh" child-repos "$g")"; }
test_exclude_from_inside_larger_repo() { _mono
                         mkdir -p "$g/.claude/memory/a" "$g/.claude/memkit-backups/t"; echo m > "$g/.claude/memory/a/x.md"; echo b > "$g/.claude/memkit-backups/t/y"
                         echo r > "$g/.claude/memkit.local"; echo '{}' > "$g/.claude/settings.local.json"
                         out=$(mk_git_exclude "$g" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/)
                         assert_eq "added	.claude/settings.local.json
added	.claude/memory/
added	.claude/memkit.local
added	.claude/memkit-backups/" "$out"
                         assert_eq 1 "$(grep -c -F -x 'packages/game/.claude/memkit.local' "$mono/.git/info/exclude")"
                         st=$(git -C "$mono" status --porcelain --untracked-files=all)
                         assert_contains "$st" "packages/game/src/a.txt"
                         case "$st" in *.claude*) fail "memkit files still show in git status: $st" ;; esac
                         assert_no_file "$g/.git"; assert_no_file "$mono/.gitignore"
                         out=$(mk_git_exclude "$g" .claude/memkit.local); assert_eq "already	.claude/memkit.local" "$out"
                         assert_eq 1 "$(grep -c -F 'memkit.local' "$mono/.git/info/exclude")"; }
test_exclude_at_repo_top_unchanged() { _gx_repo; mkdir -p "$g/sub"
                         mk_git_exclude "$g" .claude/memkit.local >/dev/null
                         assert_eq 1 "$(grep -c -F -x '.claude/memkit.local' "$g/.git/info/exclude")"
                         assert_eq "already	.claude/memkit.local" "$(cd "$g/sub" && mk_git_exclude "$g" .claude/memkit.local)"; }

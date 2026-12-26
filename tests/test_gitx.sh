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

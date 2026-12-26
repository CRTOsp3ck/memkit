test_slug()            { assert_eq "-Users-syed-bp-esl" "$(mk_slug /Users/syed/bp/esl)"
                         assert_eq "bp-ropi-esl" "$(mk_slug bp-ropi_esl)"
                         assert_eq "-private-tmp-a-other-device-proj" "$(mk_slug /private/tmp/a/other-device/proj)"; }
test_norm_windows()    { assert_eq "/c/Users/a/esl" "$(mk_norm_path 'C:\\Users\\a\\esl')"
                         assert_eq "/c/Users/a/esl" "$(mk_norm_path 'C:/Users/a/esl/')"
                         assert_eq "/c/Users/a/esl" "$(mk_norm_path '/c/Users/a/esl')"; }
test_norm_unix()       { assert_eq "/Users/syed/bp/esl" "$(mk_norm_path /Users/syed/bp/esl/)"; }
test_rel_inside()      { assert_eq "." "$(mk_rel_path /a/esl /a/esl)"
                         assert_eq "repo/src" "$(mk_rel_path /a/esl /a/esl/repo/src)"
                         assert_eq "repo" "$(mk_rel_path '/c/Users/a/esl' 'C:\\Users\\a\\esl\\repo')"; }
test_rel_outside()     { assert_exit 1 mk_rel_path /a/esl /a/esl-old
                         assert_exit 1 mk_rel_path /a/esl /a; }
test_find_session()    { fx_new; fx_chat "$HOME/p" s1
                         assert_eq "$(mk_slug "$HOME/p")" "$(mk_find_session_dir s1)"
                         assert_exit 1 mk_find_session_dir nope; }
test_child_repos()     { fx_new; r=$(fx_project ws one two); mkdir -p "$r/node_modules/x/.git" "$r/plain"
                         assert_eq "one two" "$(mk_child_repos "$r" | sort | tr '\n' ' ' | sed 's/ $//')"; }
test_child_repos_root_is_repo() { fx_new; r=$(fx_project solo); git -C "$r" init -q
                         assert_eq "." "$(mk_child_repos "$r")"; }
test_config_dir_default() { fx_new; unset CLAUDE_CONFIG_DIR
                         assert_eq "$HOME/.claude/projects" "$(mk_projects_dir)"; }
test_abs_path()        { fx_new; mkdir -p "$HOME/a/b"; assert_eq "$(cd "$HOME/a/b" && pwd)" "$(cd "$HOME/a" && mk_abs_path b)"
                         assert_eq "$(cd "$HOME/a" && pwd)" "$(cd "$HOME/a/b" && mk_abs_path ..)"
                         assert_eq "no/such/dir" "$(mk_abs_path no/such/dir)"; }

test_id_stable()       { fx_new; r=$(fx_project p); a=$(mk_project_id "$r"); assert_eq "$a" "$(mk_project_id "$r")"; }
test_id_follows_memory() { fx_new; r=$(fx_project p); mkdir -p "$r/.claude/memory"; echo mk-1-2 > "$r/.claude/memory/.memkit-id"
                         assert_eq mk-1-2 "$(mk_project_id "$r")"; }
test_record_no_dups()  { fx_new; r=$(fx_project p); mk_record_add "$r" chats . X; mk_record_add "$r" chats . X
                         assert_eq 1 "$(mk_record_list "$r" chats | wc -l | tr -d ' ')"; }
test_absent_root_not_created() { fx_new; r="$HOME/nope"
                         err=$(mk_record_add "$r" chats . X 2>&1 >/dev/null); assert_contains "$err" "skipped"
                         err=$(mk_project_id "$r" 2>&1 >/dev/null); assert_contains "$err" "does not exist"
                         assert_eq "no" "$([ -e "$r" ] && echo yes || echo no)"; }
test_id_rewrites_record() { fx_new; r=$(fx_project p); a=$(mk_project_id "$r")
                         mkdir -p "$r/.claude/memory"; echo mk-9-9 > "$r/.claude/memory/.memkit-id"
                         assert_eq mk-9-9 "$(mk_project_id "$r")"
                         assert_eq mk-9-9 "$(mk_record_list "$r" id)"
                         assert_eq 1 "$(mk_record_list "$r" id | wc -l | tr -d ' ')"; }
test_usage_exit_2()    { for c in project-id record-add record-list discover hidden-memory hidden-memory-todo mark-sorted resolve-incoming; do
                           assert_exit 2 bash "$ROOT/scripts/memkit.sh" $c; done
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" record-add /x chats
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" hidden-memory-todo /x
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" mark-sorted /x
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" resolve-incoming /x; }
test_cli_mark_sorted_discover() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r")
                         out=$(bash "$ROOT/scripts/memkit.sh" discover "$r")
                         assert_eq ".	$h" "$out"
                         mkdir -p "$(mk_projects_dir)/$h/memory"; echo x > "$(mk_projects_dir)/$h/memory/a.md"; echo x > "$(mk_projects_dir)/$h/memory/b.md"
                         assert_eq "a.md
b.md" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory-todo "$r" "$h")"
                         bash "$ROOT/scripts/memkit.sh" mark-sorted "$r" "$h" b.md
                         assert_eq "$h	b.md" "$(bash "$ROOT/scripts/memkit.sh" record-list "$r" sorted)"
                         bash "$ROOT/scripts/memkit.sh" mark-sorted "$r" "$h"
                         assert_eq "done	$h	2" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory "$r")"; }

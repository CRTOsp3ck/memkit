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
test_usage_exit_2()    { for c in project-id discover hidden-memory hidden-memory-todo mark-sorted mark-reviewed resolve-incoming; do
                           assert_exit 2 bash "$ROOT/scripts/memkit.sh" $c; done
                         assert_exit 2 mk_record_add; assert_exit 2 mk_record_add /x chats; assert_exit 2 mk_record_list /x
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" hidden-memory-todo /x
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" mark-sorted /x
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" resolve-incoming /x; }
test_cli_mark_sorted_discover() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r")
                         out=$(bash "$ROOT/scripts/memkit.sh" discover "$r")
                         assert_eq ".	$h	all" "$out"
                         mkdir -p "$(mk_projects_dir)/$h/memory"; echo x > "$(mk_projects_dir)/$h/memory/a.md"; echo x > "$(mk_projects_dir)/$h/memory/b.md"
                         assert_eq "a.md
b.md" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory-todo "$r" "$h")"
                         bash "$ROOT/scripts/memkit.sh" mark-sorted "$r" "$h" b.md
                         assert_eq "$h	b.md" "$(mk_record_list "$r" sorted)"
                         bash "$ROOT/scripts/memkit.sh" mark-sorted "$r" "$h"
                         assert_eq "done	$h	2" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory "$r")"; }

# mark-reviewed: one reviewed<TAB><file-name><TAB><date> line per file name; a newer mark replaces the old one.
test_mark_reviewed_record() { fx_new; r=$(fx_project p); mk_record_add "$r" chats . X
                         mk_mark_reviewed "$r" a.md b.md today=2026-05-01 || fail "mark failed"
                         assert_eq "a.md	2026-05-01
b.md	2026-05-01" "$(mk_record_list "$r" reviewed)"
                         mk_mark_reviewed "$r" a.md today=2026-05-01; assert_eq 2 "$(mk_record_list "$r" reviewed | wc -l | tr -d ' ')"
                         mk_mark_reviewed "$r" a.md today=2026-06-01
                         assert_eq "b.md	2026-05-01
a.md	2026-06-01" "$(mk_record_list "$r" reviewed)"; assert_eq ".	X" "$(mk_record_list "$r" chats)"; }
test_mark_reviewed_default_today_and_spaces() { fx_new; r=$(fx_project "my p"); mk_mark_reviewed "$r" "my note.md" || fail "mark failed"
                         assert_eq "my note.md	$(date +%Y-%m-%d)" "$(mk_record_list "$r" reviewed)"; }
test_mark_reviewed_refuses() { fx_new; r=$(fx_project p)
                         assert_exit 2 mk_mark_reviewed; assert_exit 2 mk_mark_reviewed "$r"; assert_exit 2 mk_mark_reviewed "$r" today=2026-05-01
                         assert_exit 2 mk_mark_reviewed "$r" a/b.md; assert_exit 2 mk_mark_reviewed "$r" "a	b.md"; assert_exit 2 mk_mark_reviewed "$r" ""
                         assert_exit 2 mk_mark_reviewed "$r" ok.md a/b.md; assert_exit 2 mk_mark_reviewed "$r" a.md today=tomorrow
                         assert_exit 2 mk_mark_reviewed "$HOME/nope" a.md
                         assert_no_file "$r/.claude/memkit.local"; assert_no_file "$HOME/nope"; }
test_mark_reviewed_cli() { fx_new; r=$(fx_project p)
                         bash "$ROOT/scripts/memkit.sh" mark-reviewed "$r" a.md today=2026-05-01 || fail "cli mark failed"
                         assert_eq "a.md	2026-05-01" "$(mk_record_list "$r" reviewed)"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" mark-reviewed "$r"; }

# Task 13: when the new record file cannot be written, the old one is left as it was and the failure is returned.
test_id_rewrite_failure_keeps_record() { fx_new; r=$(fx_project p); mkdir -p "$r/.claude/memory"; echo id-a > "$r/.claude/memory/.memkit-id"
                         printf 'id\tid-b\nchats\t.\tfolder-x\timported\n' > "$r/.claude/memkit.local"; before=$(cat "$r/.claude/memkit.local")
                         chmod 555 "$r/.claude"; mk_project_id "$r" >/dev/null 2>&1; rc=$?; chmod 755 "$r/.claude"
                         assert_eq 1 "$rc"; assert_eq "$before" "$(cat "$r/.claude/memkit.local")"
                         assert_eq "" "$(find "$r/.claude" -name 'memkit.local.tmp*')"; }

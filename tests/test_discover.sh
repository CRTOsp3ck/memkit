test_finds_root_and_child() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1; fx_chat "$r/repo" s2
                         out=$(mk_discover_chats "$r" | sort)
                         assert_contains "$out" ".	$(mk_slug "$r")"; assert_contains "$out" "repo	$(mk_slug "$r/repo")"; }
test_ignores_sibling() { fx_new; r=$(fx_project ws); fx_project ws-old >/dev/null; fx_chat "$HOME/ws-old" s9
                         assert_eq "" "$(mk_discover_chats "$r")"; }
test_mixed_stamps_group_by_folder_name() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1 3 "$r/repo"
                         printf '{"cwd":"%s","sessionId":"s1"}\n' "$r" >> "$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"
                         assert_eq ".	$(mk_slug "$r")" "$(mk_discover_chats "$r")"; }
test_windows_stamp_matches() { fx_new; mkdir -p "$(mk_projects_dir)/C--Users-a-esl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\esl","sessionId":"w1"}\n' > "$(mk_projects_dir)/C--Users-a-esl/w1.jsonl"
                         assert_eq ".	C--Users-a-esl" "$(mk_discover_chats /c/Users/a/esl 2>/dev/null)"; }
test_imported_chats_found_by_record() { fx_new; r=$(fx_project ws); fx_chat "$r" s1 3 /other/device/ws
                         assert_eq "" "$(mk_discover_chats "$r")"
                         mk_record_add "$r" chats . "$(mk_slug "$r")"
                         assert_eq ".	$(mk_slug "$r")" "$(mk_discover_chats "$r")"; }
_hm() { mkdir -p "$(mk_projects_dir)/$h/memory"; for f in "$@"; do echo x > "$(mk_projects_dir)/$h/memory/$f"; done; }
test_hidden_memory_todo_done() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm a.md
                         assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"
                         mk_mark_sorted "$r" "$h"; assert_eq "done	$h	1" "$(mk_hidden_memory "$r")"
                         assert_eq "$h	a.md" "$(mk_record_list "$r" sorted)"; }
test_hidden_memory_new_file_after_done() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm MEMORY.md a.md b.md
                         mk_mark_sorted "$r" "$h"; assert_eq "done	$h	2" "$(mk_hidden_memory "$r")"
                         _hm c.md; assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"; assert_eq "c.md" "$(mk_hidden_memory_todo "$r" "$h")"; }
test_hidden_memory_mark_by_name() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm a.md b.md c.md
                         mk_mark_sorted "$r" "$h" a.md c.md; assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"; assert_eq "b.md" "$(mk_hidden_memory_todo "$r" "$h")"
                         mk_mark_sorted "$r" "$h" a.md; mk_mark_sorted "$r" "$h"; mk_mark_sorted "$r" "$h"
                         assert_eq "done	$h	3" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"
                         assert_eq 3 "$(mk_record_list "$r" sorted | wc -l | tr -d ' ')"; }
test_hidden_memory_never_counts_index() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm MEMORY.md
                         mkdir -p "$(mk_projects_dir)/$h/memory/sub"; echo x > "$(mk_projects_dir)/$h/memory/sub/deep.md"
                         assert_eq "" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"
                         _hm a.md; assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"; assert_eq "a.md" "$(mk_hidden_memory_todo "$r" "$h")"
                         mk_mark_sorted "$r" "$h"; assert_eq "$h	a.md" "$(mk_record_list "$r" sorted)"; }
test_hidden_memory_folder_line_ignored() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm a.md
                         mk_record_add "$r" sorted "$h"; assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"; }
test_mark_sorted_refuses_bad_names() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r"); _hm a.md
                         assert_exit 2 mk_mark_sorted "$r" "$h" "x/y.md"; assert_exit 2 mk_mark_sorted "$r" "$h" ""; assert_exit 2 mk_mark_sorted "$r"
                         assert_eq "" "$(mk_record_list "$r" sorted)"; }
test_stale_record_dropped() { fx_new; r=$(fx_project ws); mk_record_add "$r" chats . gone-folder
                         assert_eq "" "$(mk_discover_chats "$r")"; }
test_chat_without_stamp() { fx_new; r=$(fx_project ws); h=$(mk_slug "$r"); mkdir -p "$(mk_projects_dir)/$h"
                         echo '{"type":"summary"}' > "$(mk_projects_dir)/$h/s1.jsonl"
                         assert_eq "" "$(mk_discover_chats "$r")"; }
test_paths_with_spaces() { fx_new; r=$(fx_project "my ws" "re po"); fx_chat "$r" s1; fx_chat "$r/re po" s2
                         out=$(mk_discover_chats "$r" | sort)
                         assert_contains "$out" ".	$(mk_slug "$r")"; assert_contains "$out" "re po	$(mk_slug "$r/re po")"; }
test_hidden_memory_no_md() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r")
                         mkdir -p "$(mk_projects_dir)/$h/memory"; echo x > "$(mk_projects_dir)/$h/memory/a.txt"
                         assert_eq "" "$(mk_hidden_memory "$r")"; }
test_discover_relative_root() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         assert_eq ".	$(mk_slug "$r")" "$(cd "$HOME" && mk_discover_chats ws)"
                         assert_eq ".	$(mk_slug "$r")" "$(cd "$r" && mk_discover_chats .)"; }

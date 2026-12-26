test_finds_root_and_child() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1; fx_chat "$r/repo" s2
                         out=$(mk_discover_chats "$r" | sort)
                         assert_contains "$out" ".	$(mk_slug "$r")"; assert_contains "$out" "repo	$(mk_slug "$r/repo")"; }
test_ignores_sibling() { fx_new; r=$(fx_project ws); fx_project ws-old >/dev/null; fx_chat "$HOME/ws-old" s9
                         assert_eq "" "$(mk_discover_chats "$r")"; }
test_mixed_stamps_group_by_folder_name() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1 3 "$r/repo"
                         printf '{"cwd":"%s","sessionId":"s1"}\n' "$r" >> "$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"; }
test_windows_stamp_matches() { fx_new; mkdir -p "$(mk_projects_dir)/C--Users-a-esl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\esl","sessionId":"w1"}\n' > "$(mk_projects_dir)/C--Users-a-esl/w1.jsonl"
                         assert_eq ".	C--Users-a-esl	all" "$(mk_discover_chats /c/Users/a/esl 2>/dev/null)"; }
test_imported_chats_found_by_record() { fx_new; r=$(fx_project ws); fx_chat "$r" s1 3 /other/device/ws
                         assert_eq "" "$(mk_discover_chats "$r")"
                         mk_record_add "$r" chats . "$(mk_slug "$r")"
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"; }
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
                         assert_eq ".	$(mk_slug "$r")	all" "$(cd "$HOME" && mk_discover_chats ws)"
                         assert_eq ".	$(mk_slug "$r")	all" "$(cd "$r" && mk_discover_chats .)"; }

# Task 11: a hidden folder is "all" (started inside the root) or "part" (started elsewhere, some chats worked inside).
test_discover_mode_all_for_started_inside() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1; fx_chat "$r/repo" s2
                         assert_eq ".	$(mk_slug "$r")	all
repo	$(mk_slug "$r/repo")	all" "$(mk_discover_chats "$r" | sort)"
                         assert_eq ".	$(mk_slug "$r")	all
repo	$(mk_slug "$r/repo")	all" "$(mk_record_list "$r" chats | sort)"; }
test_discover_mode_part_for_started_outside() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         fx_chat "$HOME" h1 3 "$r"; fx_chat "$HOME" h2; fx_chat "$HOME" h3 3 "$HOME/ws2"; fx_chat "$HOME/other" o1
                         assert_eq ".	$(mk_slug "$r")	all
.	$(mk_slug "$HOME")	part" "$(mk_discover_chats "$r" | sort -t "$MK_TAB" -k3)"
                         assert_eq ".	$(mk_slug "$HOME")	part" "$(bash "$ROOT/scripts/memkit.sh" discover "$r" | grep part)"; }
test_discover_prefix_sibling_not_taken() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h1 3 "$HOME/ws2"
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"; }
test_discover_old_record_line_without_mode() { fx_new; r=$(fx_project ws); fx_chat "$HOME" h1 3 "$r"; fx_chat "$HOME" h2
                         fx_chat "$HOME/moved" m1; fx_chat "$r/sub" s1
                         mk_record_add "$r" chats . "$(mk_slug "$HOME")"; mk_record_add "$r" chats . "$(mk_slug "$HOME/moved")"
                         mk_record_add "$r" chats sub "$(mk_slug "$r/sub")"
                         assert_eq ".	$(mk_slug "$HOME")	part
.	$(mk_slug "$HOME/moved")	all
sub	$(mk_slug "$r/sub")	all" "$(mk_discover_chats "$r")"; }
test_discover_recorded_part_stays_part() { fx_new; r=$(fx_project ws); fx_chat "$HOME/moved" m1
                         mk_record_add "$r" chats . "$(mk_slug "$HOME/moved")" part
                         assert_eq ".	$(mk_slug "$HOME/moved")	part" "$(mk_discover_chats "$r")"; }
test_outside_chats_counts_inside_stamps() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1
                         fx_chat "$HOME" h1 3 "$r"; fx_chat "$HOME" h2 3 "$r/repo"; fx_chat "$HOME" h3; fx_chat "$HOME" h4 3 "$HOME/ws2"
                         fx_chat "$HOME/elsewhere" e1 3 "$r"
                         assert_eq ".	$(mk_slug "$HOME")	part" "$(mk_discover_chats "$r" | grep -F -- "$(mk_slug "$HOME")	")"
                         assert_eq "$(mk_slug "$HOME")	2
$(mk_slug "$HOME/elsewhere")	1" "$(mk_outside_chats "$r" | sort)"
                         assert_eq "$(mk_slug "$HOME")	2
$(mk_slug "$HOME/elsewhere")	1" "$(bash "$ROOT/scripts/memkit.sh" outside-chats "$r" | sort)"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" outside-chats; }
test_outside_chats_none() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h1
                         assert_exit 0 mk_outside_chats "$r"; assert_eq "" "$(mk_outside_chats "$r")"
                         mk_record_add "$r" chats . "$(mk_slug "$HOME/gone")" part; fx_chat "$HOME/gone" g1
                         assert_eq "" "$(bash "$ROOT/scripts/memkit.sh" outside-chats "$r")"; }
test_outside_chats_windows_stamp() { fx_new; p="$(mk_projects_dir)/C--Users-a"; mkdir -p "$p"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\esl","sessionId":"w1"}\n' > "$p/w1.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\esl2","sessionId":"w2"}\n' > "$p/w2.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a","sessionId":"w3"}\n' > "$p/w3.jsonl"
                         assert_eq ".	C--Users-a	part" "$(mk_discover_chats /c/Users/a/esl 2>/dev/null)"
                         assert_eq "C--Users-a	1" "$(mk_outside_chats /c/Users/a/esl 2>/dev/null)"; }
test_hidden_memory_skips_part_folder() { fx_new; r=$(fx_project ws); fx_chat "$HOME" h1 3 "$r"; h=$(mk_slug "$HOME"); _hm a.md b.md
                         assert_eq ".	$h	part" "$(mk_discover_chats "$r")"
                         assert_eq "" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"
                         assert_eq "" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory-todo "$r" "$h")"; }
test_outside_chats_windows_collision() { fx_new; p="$(mk_projects_dir)/C--Users-a-ws-b"; mkdir -p "$p"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws\\\\b","sessionId":"w1"}\n' > "$p/w1.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws-b","sessionId":"w2"}\n' > "$p/w2.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws-b","sessionId":"w3"}\n{"cwd":"C:\\\\Users\\\\a\\\\ws\\\\b","sessionId":"w3"}\n' > "$p/w3.jsonl"
                         assert_eq "b	C--Users-a-ws-b	all" "$(mk_discover_chats /c/Users/a/ws 2>/dev/null)"
                         assert_eq "C--Users-a-ws-b	1" "$(mk_outside_chats /c/Users/a/ws 2>/dev/null)"; }

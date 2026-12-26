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
test_hidden_memory_todo_done() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; h=$(mk_slug "$r")
                         mkdir -p "$(mk_projects_dir)/$h/memory"; echo x > "$(mk_projects_dir)/$h/memory/a.md"
                         assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"
                         mk_record_add "$r" sorted "$h"; assert_eq "done	$h	1" "$(mk_hidden_memory "$r")"; }

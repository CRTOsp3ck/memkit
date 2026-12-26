test_id_stable()       { fx_new; r=$(fx_project p); a=$(mk_project_id "$r"); assert_eq "$a" "$(mk_project_id "$r")"; }
test_id_follows_memory() { fx_new; r=$(fx_project p); mkdir -p "$r/.claude/memory"; echo mk-1-2 > "$r/.claude/memory/.memkit-id"
                         assert_eq mk-1-2 "$(mk_project_id "$r")"; }
test_record_no_dups()  { fx_new; r=$(fx_project p); mk_record_add "$r" chats . X; mk_record_add "$r" chats . X
                         assert_eq 1 "$(mk_record_list "$r" chats | wc -l | tr -d ' ')"; }

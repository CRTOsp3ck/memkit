list() { tar -tzf "$1" | sort; }
test_export_basic()    { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1; fx_side "$r" s1; fx_chat "$r/repo" s2
                         fx_memory "$r" promo recon; echo hi > "$r/CLAUDE.md"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(list "$p")
                         assert_file "$p"; assert_contains "$out" "chats_total=2"
                         assert_contains "$l" "memkit-pack/manifest.txt"; assert_contains "$l" "memkit-pack/CLAUDE.md"
                         assert_contains "$l" "memkit-pack/memory/promo/recon.md"; assert_contains "$l" "memkit-pack/memory/.memkit-id"
                         assert_contains "$l" "s1.jsonl"; assert_contains "$l" "s1/subagents/a.jsonl"; assert_contains "$l" "s2.jsonl"; }
test_export_default_out_is_parent() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         p=$(mk_export "$r" 2>/dev/null | sed -n 's/^pack=//p'); assert_eq "$HOME" "$(dirname "$p")"; }
test_export_warns()    { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         assert_contains "$(mk_export "$r" 2>&1 >/dev/null)" "Keep it on your own devices. Do not share it."; }
test_export_manifest() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; p=$(mk_export "$r" 2>/dev/null | sed -n 's/^pack=//p')
                         m=$(tar -xzOf "$p" memkit-pack/manifest.txt)
                         assert_contains "$m" "format=1"; assert_contains "$m" "source_root=$r"
                         assert_contains "$m" "claude_version=2.1.358"; assert_contains "$m" "account=acct-test"; }
test_export_since()    { fx_new; r=$(fx_project ws); fx_chat "$r" old; fx_chat "$r" new
                         touch -t 202001010000 "$(mk_projects_dir)/$(mk_slug "$r")/old.jsonl"
                         out=$(mk_export "$r" --since 2026-01-01 2>/dev/null); assert_contains "$out" "chats_total=1"; }
test_export_extra_goes_to_root_group() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME/moved" s7
                         out=$(mk_export "$r" --extra "$(mk_slug "$HOME/moved")" 2>/dev/null)
                         assert_contains "$out" "group=.	2"; }
test_export_spaces()   { fx_new; r=$(fx_project "My Games"); fx_chat "$r" s1; mkdir "$HOME/out dir"
                         p=$(mk_export "$r" --out "$HOME/out dir" 2>/dev/null | sed -n 's/^pack=//p'); assert_file "$p"; }
test_export_empty_project() { fx_new; r=$(fx_project bare); out=$(mk_export "$r" 2>/dev/null)
                         assert_contains "$out" "chats_total=0"; assert_contains "$out" "memory_files=0"
                         assert_file "$(echo "$out" | sed -n 's/^pack=//p')"; }
test_export_keeps_file_times() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; f="$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"
                         touch -t 202506011200 "$f"; p=$(mk_export "$r" 2>/dev/null | sed -n 's/^pack=//p')
                         mkdir "$FX/x"; tar -xzf "$p" -C "$FX/x"; g=$(find "$FX/x" -name s1.jsonl)
                         [ ! "$g" -nt "$f" ] && [ ! "$f" -nt "$g" ] || fail "file time changed"; }

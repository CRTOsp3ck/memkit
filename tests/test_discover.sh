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
                         mk_record_add "$r" chats . "$(mk_slug "$r")" imported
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
repo	$(mk_slug "$r/repo")	all" "$(mk_discover_chats "$r" | sort)"; }
test_discover_mode_part_for_started_outside() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         fx_chat_moved "$HOME" h1 "$r"; fx_chat "$HOME" h2; fx_chat "$HOME" h3 3 "$HOME/ws2"; fx_chat "$HOME/other" o1
                         assert_eq ".	$(mk_slug "$r")	all
.	$(mk_slug "$HOME")	part" "$(mk_discover_chats "$r" | sort -t "$MK_TAB" -k3)"
                         assert_eq ".	$(mk_slug "$HOME")	part" "$(bash "$ROOT/scripts/memkit.sh" discover "$r" | grep part)"; }
test_discover_prefix_sibling_not_taken() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h1 3 "$HOME/ws2"
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"; }
# A record line never makes a folder "all" unless import wrote it (mode "imported").
test_discover_old_record_line_without_mode() { fx_new; r=$(fx_project ws); h=$(mk_slug "$HOME"); fx_chat "$HOME" e1
                         echo '{"type":"summary","summary":"Employer payroll migration"}' > "$(mk_projects_dir)/$h/sum1.jsonl"; _hm a.md
                         fx_chat "$r/sub" s1
                         mk_record_add "$r" chats . "$h"; mk_record_add "$r" chats sub "$(mk_slug "$r/sub")"
                         assert_eq "sub	$(mk_slug "$r/sub")	all" "$(mk_discover_chats "$r")"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         case "$(tar -tzf "$p")" in *e1*|*sum1*) fail "home folder chat packed" ;; esac
                         assert_eq "" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"; }
test_discover_record_mode_trusted_only_when_imported() { fx_new; r=$(fx_project ws); fx_chat "$HOME/moved" m1; fx_chat "$HOME/other" o1
                         mk_record_add "$r" chats . "$(mk_slug "$HOME/moved")" all; mk_record_add "$r" chats . "$(mk_slug "$HOME/other")" part
                         assert_eq "" "$(mk_discover_chats "$r")"
                         mk_record_add "$r" chats . "$(mk_slug "$HOME/moved")" imported
                         assert_eq ".	$(mk_slug "$HOME/moved")	all" "$(mk_discover_chats "$r")"; }
# Discovery writes no record lines; only import does.
test_discover_writes_no_record() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mk_discover_chats "$r" >/dev/null
                         assert_eq "" "$(mk_record_list "$r" chats)"; }
# A folder is "all" only when some chat in it was started inside the root (its first stamp).
test_discover_sibling_only_folder_is_part() { fx_new; r=$(fx_project ws b); n=$(mk_slug "$r/b"); d="$(mk_projects_dir)/$n"
                         fx_chat_moved "$HOME/ws-b" x1 "$r/b"; fx_chat "$HOME/ws-b" x2
                         echo '{"type":"summary","summary":"sibling summary text"}' > "$d/x3.jsonl"; h=$n; _hm a.md
                         assert_eq "b	$n	part" "$(mk_discover_chats "$r")"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         case "$(tar -tzf "$p")" in *x1*|*x2*|*x3*) fail "sibling chat packed" ;; esac
                         assert_contains "$out" "outside_chats=1"
                         out=$(mk_export "$r" --include-outside 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$(tar -tzf "$p")" "x1.jsonl"; case "$(tar -tzf "$p")" in *x2*|*x3*) fail "sibling chat packed" ;; esac
                         assert_eq "" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$n")"; }
test_discover_root_folder_name_not_slug() { fx_new; r=$(fx_project ws); d="$(mk_projects_dir)/odd-name-1a2b"; mkdir -p "$d"
                         printf '{"cwd":"%s","sessionId":"live"}\n' "$r" > "$d/live.jsonl"
                         printf '{"cwd":"/other/device/ws","sessionId":"imp"}\n' > "$d/imp.jsonl"
                         echo '{"type":"summary"}' > "$d/nost.jsonl"
                         assert_eq ".	odd-name-1a2b	all" "$(mk_discover_chats "$r")"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(tar -tzf "$p")
                         assert_contains "$out" "chats_total=1"; assert_contains "$out" "outside_chats=0"; assert_contains "$out" "foreign_chats=2"
                         assert_contains "$l" "live.jsonl"; case "$l" in *imp.jsonl*|*nost.jsonl*) fail "chat not started here packed" ;; esac
                         mk_record_add "$r" imported-chat imp
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(tar -tzf "$p")
                         assert_contains "$out" "chats_total=3"; assert_contains "$out" "outside_chats=0"; assert_contains "$out" "foreign_chats=0"
                         assert_contains "$l" "live.jsonl"; assert_contains "$l" "imp.jsonl"; assert_contains "$l" "nost.jsonl"; }
# Look-alike names are compared without letter case (case-insensitive file systems).
test_lookalike_case_mac() { fx_new; r=$(fx_project ws b); n=$(mk_slug "$r/b"); d="$(mk_projects_dir)/$n"
                         fx_chat "$r/b" c1; mkdir -p "$d"; printf '{"cwd":"%s","sessionId":"up1"}\n' "$HOME/WS-b" > "$d/up1.jsonl"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         case "$(tar -tzf "$p")" in *up1*) fail "look-alike in other case packed" ;; esac
                         assert_contains "$out" "foreign_chats=1"; }
test_lookalike_case_windows() { fx_new; p="$(mk_projects_dir)/c--Users-a-ws-b"; mkdir -p "$p"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws\\\\b","sessionId":"w1"}\n' > "$p/w1.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws-b","sessionId":"w2"}\n' > "$p/w2.jsonl"
                         assert_eq "b	c--Users-a-ws-b	all" "$(mk_discover_chats /c/Users/a/ws 2>/dev/null)"
                         assert_eq "foreign	$p/w2.jsonl
own	$p/w1.jsonl" "$(_mk_folder_files /c/Users/a/ws "$p" all | sort)"; }
# hidden-memory: an "all" folder that holds a look-alike chat has memories nobody can tell apart.
test_hidden_memory_shared_row() { fx_new; r=$(fx_project ws b); n=$(mk_slug "$r/b"); h=$n
                         fx_chat "$r/b" c1; fx_chat "$HOME/ws-b" c2; _hm a.md b.md
                         assert_eq "shared	$n	2" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$n")"
                         assert_eq "shared	$n	2" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory "$r")"; }
test_outside_chats_counts_inside_stamps() { fx_new; r=$(fx_project ws repo); fx_chat "$r" s1
                         fx_chat_moved "$HOME" h1 "$r"; fx_chat_moved "$HOME" h2 "$r/repo"; fx_chat "$HOME" h3; fx_chat "$HOME" h4 3 "$HOME/ws2"
                         fx_chat_moved "$HOME/elsewhere" e1 "$r"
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
                         printf '{"cwd":"C:\\\\Users\\\\a","sessionId":"w1"}\n{"cwd":"C:\\\\Users\\\\a\\\\esl","sessionId":"w1"}\n' > "$p/w1.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\esl2","sessionId":"w2"}\n' > "$p/w2.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a","sessionId":"w3"}\n' > "$p/w3.jsonl"
                         assert_eq ".	C--Users-a	part" "$(mk_discover_chats /c/Users/a/esl 2>/dev/null)"
                         assert_eq "C--Users-a	1" "$(mk_outside_chats /c/Users/a/esl 2>/dev/null)"; }
test_hidden_memory_skips_part_folder() { fx_new; r=$(fx_project ws); fx_chat_moved "$HOME" h1 "$r"; h=$(mk_slug "$HOME"); _hm a.md b.md
                         assert_eq ".	$h	part" "$(mk_discover_chats "$r")"
                         assert_eq "" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"
                         assert_eq "" "$(bash "$ROOT/scripts/memkit.sh" hidden-memory-todo "$r" "$h")"; }
test_outside_chats_windows_collision() { fx_new; p="$(mk_projects_dir)/C--Users-a-ws-b"; mkdir -p "$p"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws\\\\b","sessionId":"w1"}\n' > "$p/w1.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws-b","sessionId":"w2"}\n' > "$p/w2.jsonl"
                         printf '{"cwd":"C:\\\\Users\\\\a\\\\ws-b","sessionId":"w3"}\n{"cwd":"C:\\\\Users\\\\a\\\\ws\\\\b","sessionId":"w3"}\n' > "$p/w3.jsonl"
                         assert_eq "b	C--Users-a-ws-b	all" "$(mk_discover_chats /c/Users/a/ws 2>/dev/null)"
                         assert_eq "C--Users-a-ws-b	1" "$(mk_outside_chats /c/Users/a/ws 2>/dev/null)"; }
# "Inside the root" also asks the file system: the same folder in another letter case, or through a symlink.
test_inside_rel_string_and_missing() { fx_new; r=$(fx_project ws); mkdir -p "$HOME/ws-b"
                         assert_eq "not-made/x" "$(_mk_inside_rel "$r" "$r/not-made/x")"
                         assert_exit 1 _mk_inside_rel "$r" "$HOME/nope/ws"; assert_exit 1 _mk_inside_rel "$r" "$HOME/ws-b"
                         assert_exit 1 _mk_inside_rel "$r" "$HOME"; }
test_inside_rel_other_case() { fx_new; r=$(fx_project ws repo); d="$(mk_projects_dir)/$(mk_slug "$r")"; mkdir -p "$d"
                         printf '{"cwd":"%s","sessionId":"k1"}\n{"cwd":"%s","sessionId":"k1"}\n' "$HOME/WS" "$HOME/WS/Repo" > "$d/k1.jsonl"
                         out=$(mk_export "$r" 2>/dev/null); rc=$?; assert_eq 0 "$rc"
                         if [ -d "$HOME/WS" ]; then
                           assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"
                           assert_eq "Repo" "$(_mk_inside_rel "$r" "$HOME/WS/Repo")"
                           assert_contains "$out" "chats_total=1"; assert_contains "$out" "foreign_chats=0"
                         fi; }
test_inside_rel_symlink_root() { fx_new; real=$(fx_project real-ws); ln -s "$real" "$HOME/link-ws"; fx_chat "$real" s1
                         assert_eq ".	$(mk_slug "$real")	all" "$(mk_discover_chats "$HOME/link-ws")"
                         assert_contains "$(mk_export "$HOME/link-ws" --out "$HOME" 2>/dev/null)" "chats_total=1"
                         fx_new; real=$(fx_project real-ws); ln -s "$real" "$HOME/link-ws"; fx_chat "$HOME/link-ws" s2
                         assert_eq ".	$(mk_slug "$HOME/link-ws")	all" "$(mk_discover_chats "$real")"
                         assert_contains "$(mk_export "$real" 2>/dev/null)" "chats_total=1"; }

# _within <seconds> <command...>: runs the command in the background; fails if it is still running after
# that long (and stops it), returning 2. Otherwise returns 0; output goes to $FX/within.out, exit code to $FX/within.rc.
_within() { local s="$1" i=0 pid; shift; ( "$@" ) > "$FX/within.out" 2>&1 & pid=$!
            while kill -0 "$pid" 2>/dev/null; do
              if [ "$i" -ge $((s * 10)) ]; then kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; fail "still running after ${s}s: $*"; return 2; fi
              sleep 0.1; i=$((i + 1))
            done
            wait "$pid"; echo $? > "$FX/within.rc"; return 0; }
# A stamp is a folder a session worked in, always absolute: a relative "cwd" (a tool's input) is not one.
test_relative_cwd_is_not_a_stamp() { fx_new; r=$(fx_project ws); mkdir -p "$r/src"; fx_chat "$r" s1; d="$(mk_projects_dir)/-Users-someone-other"; mkdir -p "$d"
                         printf '{"type":"assistant","input":{"command":"ls","cwd":"src"}}\n' > "$d/t1.jsonl"
                         printf '{"type":"assistant","input":{"cwd":"."}}\n{"cwd":""}\n{"cwd":".."}\n' > "$d/t2.jsonl"
                         cd "$r" || return 1
                         _within 10 mk_discover_chats "$r" || return 1; assert_eq ".	$(mk_slug "$r")	all" "$(cat "$FX/within.out")"
                         _within 10 _mk_inside_rel "$r" src || return 1; _within 10 _mk_inside_rel "$r" . || return 1
                         assert_exit 1 _mk_inside_rel "$r" src; assert_exit 1 _mk_inside_rel "$r" .; assert_exit 1 _mk_inside_rel "$r" ""; }
test_tool_cwd_dot_not_outside() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h1
                         printf '{"type":"assistant","input":{"command":"ls","cwd":"."}}\n' >> "$(mk_projects_dir)/$(mk_slug "$HOME")/h1.jsonl"
                         cd "$r" || return 1
                         _within 10 mk_outside_chats "$r" || return 1; assert_eq "" "$(cat "$FX/within.out")"
                         _within 20 mk_export "$r" --include-outside --out "$HOME" || return 1
                         assert_contains "$(cat "$FX/within.out")" "chats_total=1"; assert_contains "$(cat "$FX/within.out")" "outside_chats=0"; }
test_first_absolute_stamp_is_start() { fx_new; r=$(fx_project ws); mkdir -p "$r/src"; d="$(mk_projects_dir)/-x-y"; mkdir -p "$d"
                         printf '{"input":{"cwd":"src"}}\n{"cwd":"%s"}\n' "$r" > "$d/a1.jsonl"
                         cd "$r" || return 1
                         _within 10 mk_discover_chats "$r" || return 1; assert_eq ".	-x-y	all" "$(cat "$FX/within.out")"; }
# Many stamps far from the root give no row (the fast path must still be right).
test_discover_ignores_300_outside_stamps() { fx_new; r=$(fx_project work/ws); fx_chat "$r" s1; i=0
                         while [ $i -lt 300 ]; do i=$((i + 1)); d="$(mk_projects_dir)/-o-$((i % 10))"; mkdir -p "$d"; p="$HOME/o$i/p"
                           [ $((i % 2)) -eq 0 ] && mkdir -p "$p"; printf '{"cwd":"%s"}\n' "$p" >> "$d/c$((i % 7)).jsonl"; done
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"; }
# Two names for one folder on disk (a file system that ignores letter case) give one row.
test_same_folder_two_spellings_one_row() { fx_new; r=$(fx_project dst/ws); D="$(mk_projects_dir)/$(mk_slug "$HOME/DST/ws")"; mkdir -p "$D"
                         printf '{"cwd":"%s"}\n{"cwd":"%s"}\n' "$HOME/DST/ws" "$r" > "$D/c1.jsonl"
                         printf '{"cwd":"%s"}\n{"cwd":"%s"}\n' "$HOME/dst-ws" "$r" > "$D/o1.jsonl"
                         printf '{"cwd":"%s"}\n' "$HOME/dst-ws" > "$D/f1.jsonl"
                         mk_record_add "$r" chats . "$(mk_slug "$r")" imported
                         if [ -d "$(mk_projects_dir)/$(mk_slug "$r")" ]; then
                           assert_eq 1 "$(mk_discover_chats "$r" | grep -c .)"; assert_eq 1 "$(mk_outside_chats "$r" | grep -c .)"
                           out=$(mk_export "$r" 2>/dev/null); assert_contains "$out" "outside_chats=1"; assert_contains "$out" "foreign_chats=1"
                         else
                           assert_exit 0 mk_discover_chats "$r"
                         fi; }

# Task 12: a stamp is read with its JSON escapes, so a '"' in a folder name does not end it early.
test_quote_in_sibling_name_not_the_project() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         fx_chat "$r\"x" s9 3 "$r\\\"x"; h=$(mk_slug "$r\"x")
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=1"; case "$(tar -tzf "$p")" in *s9*) fail "sibling chat packed" ;; esac
                         assert_eq "" "$(mk_outside_chats "$r")"; [ "$h" != "$(mk_slug "$r")" ] || fail "fixture: same slug"; }
test_quote_in_root_name_found() { fx_new; r=$(fx_project 'w"s' 're"po'); e="${r//\"/\\\"}"
                         fx_chat "$r" s1 3 "$e"; fx_chat "$r/re\"po" s2 3 "$e/re\\\"po"
                         assert_eq ".	$(mk_slug "$r")	all
re\"po	$(mk_slug "$r/re\"po")	all" "$(mk_discover_chats "$r" | sort)"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=2"; assert_contains "$(tar -tzf "$p")" "s1.jsonl"; assert_contains "$(tar -tzf "$p")" "s2.jsonl"; }
test_stamp_unescapes_json() { _mk_stamp_into '"cwd":"/a/b\\\"c\\\\d\"e"'; assert_eq '/a/b\"c\\d"e' "$MK_R"
                         _mk_stamp_into '"cwd":"C:\\Users\\x"'; assert_eq 'C:\Users\x' "$MK_R"; }

# Task 13 (F14): in a chat folder that counts as the project's, a chat whose first stamp is outside the root is
# never the project's own, whatever its folder name; only import's record (imported-chat) makes it own.
# h1 is a chat copied by hand into the project's chat folder: started in $HOME/elsewhere, never in the root.
_handcopy() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; d="$(mk_projects_dir)/$(mk_slug "$r")"
              printf '{"cwd":"%s","sessionId":"h1"}\n{"cwd":"%s","sessionId":"h1"}\n' "$HOME/elsewhere" "$HOME/elsewhere/x" > "$d/h1.jsonl"; }
test_handcopied_chat_left_out() { _handcopy
                         assert_eq ".	$(mk_slug "$r")	all" "$(mk_discover_chats "$r")"
                         out=$(mk_export "$r" 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=1"; assert_contains "$out" "foreign_chats=1"; assert_contains "$out" "outside_chats=0"
                         case "$(tar -tzf "$p")" in *h1*) fail "hand-copied chat packed" ;; esac
                         assert_contains "$(cat "$FX/err")" "memkit: 1 chats in this project's chat folders were not started in this project and were not brought in by import, so they were left out. To pack a chat folder whole, name it with --extra."
                         assert_eq "" "$(mk_outside_chats "$r")"
                         out=$(mk_export "$r" --extra "$(mk_slug "$r")" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=2"; assert_contains "$out" "foreign_chats=0"; assert_contains "$(tar -tzf "$p")" "h1.jsonl"; }
test_handcopied_chat_with_inside_stamp_is_outside() { _handcopy; printf '{"cwd":"%s","sessionId":"h1"}\n' "$r" >> "$d/h1.jsonl"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=1"; assert_contains "$out" "outside_chats=1"; assert_contains "$out" "foreign_chats=0"
                         case "$(tar -tzf "$p")" in *h1*) fail "outside chat packed without --include-outside" ;; esac
                         assert_eq "$(mk_slug "$r")	1" "$(mk_outside_chats "$r")"
                         out=$(mk_export "$r" --include-outside 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=2"; assert_contains "$out" "outside_included=yes"; assert_contains "$(tar -tzf "$p")" "h1.jsonl"; }
# No stamp: own, unless the folder holds a chat started elsewhere (then nobody can tell whose it is).
test_nostamp_chat_own_unless_folder_has_started_elsewhere() { _handcopy; echo '{"type":"summary"}' > "$d/n1.jsonl"
                         assert_eq "foreign	$d/h1.jsonl
foreign	$d/n1.jsonl
own	$d/s1.jsonl" "$(_mk_folder_files "$r" "$d" all | sort)"
                         rm "$d/h1.jsonl"; printf '{"cwd":"%s","sessionId":"s1"}\n{"cwd":"/tmp/later","sessionId":"s1"}\n' "$r" > "$d/s1.jsonl"
                         assert_eq "own	$d/n1.jsonl
own	$d/s1.jsonl" "$(_mk_folder_files "$r" "$d" all | sort)"; }
# hidden-memory: an "all" folder that holds a chat started elsewhere is "shared"; its memories are never offered.
test_hidden_memory_shared_for_handcopied_chat() { _handcopy; h=$(mk_slug "$r"); _hm a.md
                         assert_eq "shared	$h	1" "$(mk_hidden_memory "$r")"; assert_eq "" "$(mk_hidden_memory_todo "$r" "$h")"
                         mk_record_add "$r" imported-chat h1; assert_eq "todo	$h	1" "$(mk_hidden_memory "$r")"; }
# Task 13: a chat folder of any size is read whole (file names go to grep and awk in batches, never one long list).
test_discover_folder_of_3000_chats() { fx_new; r=$(fx_project work/ws); d="$(mk_projects_dir)/-o-big"; mkdir -p "$d"; i=0
                         # Long names (about 245 characters each), so the 3,000 names together pass the 1 MB argument limit of macOS.
                         long=$(printf '%0235d' 0)
                         while [ $i -lt 3000 ]; do i=$((i + 1)); printf '{"cwd":"/o/%s"}\n' "$i" > "$d/$long-$i.jsonl"; done
                         printf '{"cwd":"%s","sessionId":"in1"}\n' "$r" > "$d/zz-in1.jsonl"
                         assert_eq ".	-o-big	all" "$(mk_discover_chats "$r" 2>"$FX/err")"; assert_eq "" "$(cat "$FX/err")"
                         assert_eq "own	$d/zz-in1.jsonl" "$(_mk_folder_files "$r" "$d" all | grep '^own')"
                         assert_eq 3000 "$(_mk_folder_files "$r" "$d" all | grep -c '^foreign')"; }

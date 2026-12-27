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
test_export_copy_failure_stops() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$r" s2; mkdir "$HOME/o"
                         f="$(mk_projects_dir)/$(mk_slug "$r")/s2.jsonl"; chmod 000 "$f"
                         out=$(mk_export "$r" --out "$HOME/o" 2>"$FX/err"); rc=$?; chmod 644 "$f"
                         [ "$rc" -ne 0 ] || fail "expected non-zero exit"
                         case "$out" in *pack=*) fail "printed a pack line" ;; esac
                         assert_contains "$(cat "$FX/err")" "s2.jsonl"
                         assert_eq "" "$(find "$HOME/o" -name '*.tar.gz')"; }
test_export_unwritable_out() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mkdir "$HOME/o"; chmod 500 "$HOME/o"
                         out=$(mk_export "$r" --out "$HOME/o" 2>"$FX/err"); rc=$?; chmod 755 "$HOME/o"
                         [ "$rc" -ne 0 ] || fail "expected non-zero exit"
                         assert_contains "$(cat "$FX/err")" "no pack written"
                         assert_eq "" "$(find "$HOME/o" -name '*.tar.gz')"; }
test_export_relative_root() { fx_new; r=$(fx_project ws); fx_chat "$r" s1 ; ra=$(cd "$r" && pwd)
                         out=$(cd "$HOME" && mk_export ws --out "$HOME" 2>/dev/null); assert_contains "$out" "chats_total=1"
                         p=$(echo "$out" | sed -n 's/^pack=//p'); assert_contains "$(tar -xzOf "$p" memkit-pack/manifest.txt)" "source_root=$ra"
                         out=$(cd "$r" && mk_export . --out "$HOME" 2>/dev/null); assert_contains "$out" "chats_total=1"
                         p=$(echo "$out" | sed -n 's/^pack=//p'); assert_contains "$(tar -xzOf "$p" memkit-pack/manifest.txt)" "source_root=$ra"
                         assert_contains "$p" "/ws-memkit-"; }
test_export_duplicate_session_merges_sides() { fx_new; r=$(fx_project ws); fx_chat "$r" s1 3; fx_side "$r" s1
                         fx_chat "$HOME/moved" s1 6; d="$(mk_projects_dir)/$(mk_slug "$HOME/moved")/s1/tool"; mkdir -p "$d"; echo x > "$d/b.txt"
                         out=$(mk_export "$r" --extra "$(mk_slug "$HOME/moved")" 2>/dev/null)
                         assert_contains "$out" "group=.	1"; assert_contains "$out" "chats_total=1"
                         p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(list "$p")
                         assert_contains "$l" "s1/subagents/a.jsonl"; assert_contains "$l" "s1/tool/b.txt"
                         assert_eq "6" "$(tar -xzOf "$p" memkit-pack/chats/1/s1.jsonl | wc -l | tr -d ' ')"; }
test_export_skips_memory_symlinks() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_memory "$r" promo recon; echo x > "$FX/outside"
                         ln -s "$FX/outside" "$r/.claude/memory/promo/link.md"
                         out=$(mk_export "$r" 2>"$FX/err"); rc=$?; assert_eq 0 "$rc"; assert_contains "$(cat "$FX/err")" "link.md"
                         p=$(echo "$out" | sed -n 's/^pack=//p'); case "$(tar -tzf "$p")" in *link.md*) fail "symlink packed" ;; esac
                         fx_new; r2=$(fx_project ws2); fx_chat "$r2" live
                         assert_exit 0 mk_import "$p" "$r2" --session-id live --other-project-ok; }
test_export_out_tilde_goes_to_home() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         out=$(cd "$r" && mk_export "$r" --out '~/x' 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "$HOME/x" "$(dirname "$p")"; assert_file "$p"
                         assert_no_file "$r/~"; assert_eq "" "$(find "$FX" -name '~')"
                         out=$(cd "$r" && mk_export "$r" --out '~' 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "$HOME" "$(dirname "$p")"; }
test_export_relative_out_prints_absolute_pack() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mkdir -p "$HOME/o"
                         out=$(cd "$HOME" && mk_export "$r" --out o 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         case "$p" in /*) ;; *) fail "pack path not absolute: $p" ;; esac
                         assert_eq "$(cd "$HOME/o" && pwd)" "$(dirname "$p")"; assert_file "$p"; }

# Task 11: chats started outside the project ("part" folders) are packed only with --include-outside.
_outside() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat_moved "$HOME" h1 "$r"; fx_side "$HOME" h1; fx_chat "$HOME" h2; fx_side "$HOME" h2; }
test_export_leaves_outside_chats_out() { _outside
                         out=$(mk_export "$r" 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(list "$p")
                         assert_contains "$out" "chats_total=1"; assert_contains "$out" "outside_chats=1"; assert_contains "$out" "outside_included=no"
                         case "$l" in *h1*|*h2*) fail "outside chat packed" ;; esac
                         assert_contains "$(cat "$FX/err")" "memkit: 1 chats that were started outside this project but worked in it were left out. Add --include-outside to pack them."; }
test_export_include_outside() { _outside
                         out=$(mk_export "$r" --include-outside 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(list "$p")
                         assert_contains "$out" "chats_total=2"; assert_contains "$out" "outside_chats=1"; assert_contains "$out" "outside_included=yes"
                         assert_contains "$out" "group=.	2"
                         assert_contains "$l" "memkit-pack/chats/1/h1.jsonl"; assert_contains "$l" "memkit-pack/chats/1/h1/subagents/a.jsonl"
                         case "$l" in *h2*) fail "chat with no stamp inside packed" ;; esac
                         case "$(cat "$FX/err")" in *include-outside*) fail "left-out line printed" ;; esac; }
test_export_include_outside_since() { _outside; touch -t 202001010000 "$(mk_projects_dir)/$(mk_slug "$HOME")/h1.jsonl"
                         out=$(mk_export "$r" --include-outside --since 2026-01-01 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$out" "chats_total=1"; assert_contains "$out" "outside_chats=1"; assert_contains "$out" "outside_included=yes"
                         case "$(list "$p")" in *h1*|*h2*) fail "outside chat packed" ;; esac; }
test_export_no_outside_chats() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h2
                         out=$(mk_export "$r" 2>"$FX/err"); assert_contains "$out" "outside_chats=0"; assert_contains "$out" "outside_included=no"
                         case "$(cat "$FX/err")" in *include-outside*) fail "left-out line printed" ;; esac; }
test_export_extra_names_part_folder() { _outside
                         out=$(mk_export "$r" --extra "$(mk_slug "$HOME")" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(list "$p")
                         assert_contains "$out" "chats_total=3"; assert_contains "$out" "outside_chats=0"
                         assert_contains "$l" "h1.jsonl"; assert_contains "$l" "h2.jsonl"; }

# Task 11 fix: two start folders that share one hidden folder name (ws/b inside the root, ws-b outside it).
# 1 started in ws/b; 2 started in ws-b, never in the root; 3 started in ws-b, later worked in ws/b;
# 4 started in another path (another device's), never worked in the root, not recorded by import (left out: foreign);
# 5 no stamp (left out: the folder holds chats started elsewhere, so nobody can tell whose it is).
_collide() { fx_new; r=$(fx_project ws b); n=$(mk_slug "$r/b"); d="$(mk_projects_dir)/$n"
             fx_chat "$r/b" c1; fx_chat "$HOME/ws-b" c2; fx_side "$HOME/ws-b" c2
             fx_chat "$HOME/ws-b" c3; printf '{"cwd":"%s","sessionId":"c3"}\n' "$r/b" >> "$d/c3.jsonl"; fx_side "$HOME/ws-b" c3
             printf '{"cwd":"C:\\\\Users\\\\x\\\\proj\\\\b","sessionId":"c4"}\n{"cwd":"/home/other/proj/b","sessionId":"c4"}\n' > "$d/c4.jsonl"
             echo '{"type":"summary"}' > "$d/c5.jsonl"; }
_chats() { tar -tzf "$1" | sed -n 's#^memkit-pack/chats/[0-9]*/\(c[0-9]\)\.jsonl$#\1#p' | sort | tr '\n' ' '; }
test_export_collision_left_out() { _collide; [ "$(mk_slug "$HOME/ws-b")" = "$n" ] || fail "fixture: names differ"
                         out=$(mk_export "$r" 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "c1 " "$(_chats "$p")"
                         assert_contains "$out" "outside_chats=1"; assert_contains "$out" "foreign_chats=3"; assert_contains "$out" "outside_included=no"
                         case "$(tar -tzf "$p")" in *c2/*|*c3/*) fail "side folder of a left-out chat packed" ;; esac
                         assert_contains "$(cat "$FX/err")" "memkit: 3 chats in this project's chat folders were not started in this project and were not brought in by import, so they were left out. To pack a chat folder whole, name it with --extra."
                         assert_contains "$(cat "$FX/err")" "memkit: 1 chats that were started outside this project"; }
test_export_collision_include_outside() { _collide
                         out=$(mk_export "$r" --include-outside 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "c1 c3 " "$(_chats "$p")"; assert_contains "$(tar -tzf "$p")" "c3/subagents/a.jsonl"
                         case "$(tar -tzf "$p")" in *c2*) fail "chat 2 packed" ;; esac
                         assert_contains "$out" "outside_chats=1"; assert_contains "$out" "foreign_chats=3"; assert_contains "$out" "outside_included=yes"; }
test_export_collision_extra_packs_whole() { _collide
                         out=$(mk_export "$r" --extra "$n" 2>"$FX/err"); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "c1 c2 c3 c4 c5 " "$(_chats "$p")"
                         assert_contains "$out" "foreign_chats=0"; assert_contains "$out" "outside_chats=0"; assert_contains "$out" "group=b	5"
                         case "$(cat "$FX/err")" in *"not brought in by import"*) fail "foreign line printed" ;; esac; }
test_export_no_collision_key() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         out=$(mk_export "$r" 2>"$FX/err"); assert_contains "$out" "foreign_chats=0"
                         case "$(cat "$FX/err")" in *"not brought in by import"*) fail "foreign line printed" ;; esac; }
test_outside_chats_counts_collision() { _collide
                         assert_eq "$n	1" "$(mk_outside_chats "$r")"; }
test_export_collision_sibling_exists() { _collide; mkdir -p "$HOME/ws-b"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_eq "c1 " "$(_chats "$p")"; assert_contains "$out" "outside_chats=1"; assert_contains "$out" "foreign_chats=3"; }

# Task 12: --out "~name/..." is refused; two exports in one second never write over each other.
test_export_out_tilde_user_refused() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         for o in '~someone/x' '~someone' '~x~'; do
                           ( cd "$FX" && mk_export "$r" --out "$o" ) >"$FX/out" 2>"$FX/err"; rc=$?
                           assert_eq 2 "$rc"; assert_contains "$(cat "$FX/err")" "~"; assert_eq "" "$(cat "$FX/out")"
                         done
                         assert_eq "" "$(find "$FX" -name '~*')"; assert_eq "" "$(find "$FX" -name '*.tar.gz')"; }
test_export_same_second_keeps_both_packs() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mkdir -p "$HOME/o"
                         fx_project other/ws >/dev/null; fx_chat "$HOME/other/ws" s2
                         p1=$(MEMKIT_STAMP=20261226-101500 mk_export "$r" --out "$HOME/o" 2>/dev/null | sed -n 's/^pack=//p')
                         p2=$(MEMKIT_STAMP=20261226-101500 mk_export "$HOME/other/ws" --out "$HOME/o" 2>/dev/null | sed -n 's/^pack=//p')
                         p3=$(MEMKIT_STAMP=20261226-101500 mk_export "$r" --out "$HOME/o" 2>/dev/null | sed -n 's/^pack=//p')
                         assert_eq "$HOME/o/ws-memkit-20261226-101500.tar.gz" "$p1"
                         assert_eq "$HOME/o/ws-memkit-20261226-101500.2.tar.gz" "$p2"
                         assert_eq "$HOME/o/ws-memkit-20261226-101500.3.tar.gz" "$p3"
                         assert_eq 3 "$(find "$HOME/o" -name '*.tar.gz' | wc -l | tr -d ' ')"
                         assert_contains "$(tar -xzOf "$p1" memkit-pack/manifest.txt)" "source_root=$r"
                         assert_contains "$(tar -tzf "$p1")" "s1.jsonl"
                         assert_contains "$(tar -xzOf "$p2" memkit-pack/manifest.txt)" "source_root=$HOME/other/ws"
                         assert_contains "$(tar -tzf "$p2")" "s2.jsonl"; }

# Task 13 (F1): export refuses the home folder, or a folder above it, and writes nothing.
test_export_refuses_home() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat "$HOME" h1; mkdir -p "$FX/o"; ln -s "$HOME" "$FX/homelink"
                         before=$( ( cd "$FX" && find . | LC_ALL=C sort ) | cksum )
                         for d in "$HOME" "$FX" "$FX/homelink"; do
                           out=$(mk_export "$d" --out "$FX/o" 2>"$MK_RUN_TMP/err.$$"); rc=$?
                           assert_eq 2 "$rc"; assert_eq "" "$out"
                           assert_eq "The home folder cannot be a memkit project. Use the project's own folder." "$(cat "$MK_RUN_TMP/err.$$")"
                         done
                         out=$(cd "$HOME" && mk_export . --out "$FX/o" 2>/dev/null); assert_eq "" "$out"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" export "$HOME" --out "$FX/o"
                         assert_eq "$before" "$( ( cd "$FX" && find . | LC_ALL=C sort ) | cksum )"; }

# Task 13 (F2): export prints pack_in_git=yes when the folder the pack is written to is inside a git work tree.
test_export_pack_in_git() { fx_new; mono="$FX/mono"; mkdir -p "$mono/packages/game"; git init -q "$mono"; r="$mono/packages/game"; fx_chat "$r" s1
                         out=$(mk_export "$r" 2>/dev/null); assert_contains "$out" "pack_in_git=yes"
                         assert_eq "$mono/packages" "$(dirname "$(echo "$out" | sed -n 's/^pack=//p')")"
                         mkdir -p "$FX/plain"; out=$(mk_export "$r" --out "$FX/plain" 2>/dev/null); assert_contains "$out" "pack_in_git=no"
                         out=$(mk_export "$r" --out "$FX/plain/new/deep" 2>/dev/null); assert_contains "$out" "pack_in_git=no"
                         out=$(mk_export "$r" --out "$mono/new/deep" 2>/dev/null); assert_contains "$out" "pack_in_git=yes"; }

# Task 13: --since must be a real date (month 01-12, day 01-31).
test_export_since_refuses_bad_date() { fx_new; r=$(fx_project ws); fx_chat "$r" s1
                         for d in 2026-13-01 2026-00-10 2026-01-32 2026-01-00 2026-13-99 26-01-01 2026-1-01; do
                           assert_exit 2 mk_export "$r" --since "$d"
                         done
                         assert_eq "" "$(find "$r" -name '*.tar.gz')"
                         out=$(mk_export "$r" --since 2026-12-31 2>/dev/null) || fail "a real date was refused"; }
# Task 13: memory_files counts the files packed, also when the memory folder is a symbolic link.
test_export_memory_files_through_link() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mkdir -p "$FX/mem/promo" "$r/.claude"
                         echo a > "$FX/mem/promo/a.md"; echo b > "$FX/mem/b.md"; ln -s "$FX/mem" "$r/.claude/memory"
                         out=$(mk_export "$r" 2>/dev/null); p=$(printf '%s\n' "$out" | sed -n 's/^pack=//p')
                         # The two memories and the .memkit-id that export writes.
                         assert_contains "$out" "memory_files=3"; assert_eq 3 "$(tar -tzf "$p" | grep -c '^memkit-pack/memory/.*[^/]$')"; }
# Task 13 (F13): the pack holds only the manifest, CLAUDE.md, memory and chats; nothing else from .claude/.
test_export_pack_holds_only_pack_files() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_memory "$r" promo recon; echo notes > "$r/CLAUDE.md"
                         mk_record_add "$r" reviewed recon.md 2026-01-01; mkdir -p "$r/.claude/memkit-backups/20260101-000000"
                         echo old > "$r/.claude/memkit-backups/20260101-000000/x.md"; echo '{"autoMemoryDirectory":"x"}' > "$r/.claude/settings.local.json"
                         echo stray > "$r/.claude/stray.txt"; mkdir -p "$r/.claude/other"; echo s > "$r/.claude/other/s.md"; echo top > "$r/top.txt"
                         p=$(mk_export "$r" 2>/dev/null | sed -n 's/^pack=//p')
                         bad=$(tar -tzf "$p" | grep -v -e '^memkit-pack/$' -e '^memkit-pack/manifest\.txt$' -e '^memkit-pack/CLAUDE\.md$' \
                               -e '^memkit-pack/memory/' -e '^memkit-pack/chats/')
                         assert_eq "" "$bad"
                         assert_eq "" "$(tar -tzf "$p" | grep -e memkit.local -e memkit-backups -e settings.local -e stray -e 'other/' -e top.txt)"
                         assert_contains "$(tar -tzf "$p")" "memkit-pack/memory/promo/recon.md"; }

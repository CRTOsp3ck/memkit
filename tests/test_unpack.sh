test_import_roundtrip_new_path() { src; p=$PACK; fx_new; r=$(fx_project other/place/ws repo); fx_chat "$r" live
                         out=$(mk_import "$p" "$r" --session-id live); d="$(mk_projects_dir)/$(mk_slug "$r")"
                         assert_contains "$out" "chats_added=2"; assert_file "$d/s1.jsonl"; assert_file "$d/s1/subagents/a.jsonl"
                         assert_file "$(mk_projects_dir)/$(mk_slug "$r")-repo/s2.jsonl"; assert_contains "$out" "claude_md=copied"; }
test_import_chat_bytes_unchanged() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         cmp -s "$SRC_S1_COPY" "$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl" || fail "chat was rewritten"; }
test_import_twice_adds_nothing() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         out=$(mk_import "$PACK" "$r" --session-id live)
                         assert_contains "$out" "chats_added=0"; assert_contains "$out" "chats_replaced=0"; assert_contains "$out" "chats_conflict=0"; }
test_import_incoming_longer_replaces_with_backup() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         d="$(mk_projects_dir)/$(mk_slug "$r")"; head -1 "$SRC_S1_COPY" > "$d/s1.jsonl"
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "chats_replaced=1"
                         assert_eq 1 "$(find "$r/.claude/memkit-backups" -name s1.jsonl | wc -l | tr -d ' ')"; }
test_import_local_longer_kept() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; d="$(mk_projects_dir)/$(mk_slug "$r")"
                         cp "$SRC_S1_COPY" "$d/s1.jsonl"; echo '{"more":1}' >> "$d/s1.jsonl"; n=$(wc -l < "$d/s1.jsonl")
                         mk_import "$PACK" "$r" --session-id live >/dev/null; assert_eq "$n" "$(wc -l < "$d/s1.jsonl")"; }
test_import_diverged_set_aside() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; d="$(mk_projects_dir)/$(mk_slug "$r")"
                         echo '{"different":1}' > "$d/s1.jsonl"; out=$(mk_import "$PACK" "$r" --session-id live)
                         assert_contains "$out" "chats_conflict=1"; assert_eq '{"different":1}' "$(cat "$d/s1.jsonl")"
                         assert_eq 1 "$(find "$(dirname "$PACK")" -path '*-conflicts/*' -name s1.jsonl | wc -l | tr -d ' ')"; }
test_import_missing_child_is_pending() { src; fx_new; r=$(fx_project ws); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "pending_groups=repo"; assert_contains "$out" "chats_added=1"; }
test_import_group_map() { src; fx_new; r=$(fx_project ws renamed); fx_chat "$r" live
                         mk_import "$PACK" "$r" --session-id live --group-map repo=renamed >/dev/null
                         assert_file "$(mk_projects_dir)/$(mk_slug "$r")-renamed/s2.jsonl"; }
test_import_no_session_uses_existing_folder() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         assert_contains "$(mk_import "$PACK" "$r")" "chats_added=2"; }
test_import_no_session_no_folder_exits_4() { src; fx_new; r=$(fx_project ws repo); assert_exit 4 mk_import "$PACK" "$r"; }
test_import_other_project_exits_3() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_project_id "$r" >/dev/null
                         assert_exit 3 mk_import "$PACK" "$r" --session-id live; }
test_import_claude_md_differs() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; echo local > "$r/CLAUDE.md"
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "claude_md=incoming"
                         assert_eq local "$(cat "$r/CLAUDE.md")"; assert_file "$r/CLAUDE.md.incoming"; }
test_import_cleanup_risk_default_30() { src_with_old_chat; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "cleanup_period=30"; assert_contains "$out" "cleanup_risk=1"; }
test_import_cleanup_reads_setting() { src_with_old_chat; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         echo '{ "cleanupPeriodDays": 99999 }' > "$CLAUDE_CONFIG_DIR/settings.json"
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "cleanup_period=99999"; assert_contains "$out" "cleanup_risk=0"; }
test_import_keeps_file_times() { src_with_old_chat; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         g="$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"; [ ! "$g" -nt "$SRC_S1_COPY" ] && [ ! "$SRC_S1_COPY" -nt "$g" ] || fail "file time changed"; }
test_import_records_folders() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_contains "$(mk_record_list "$r" chats)" "repo	$(mk_slug "$r")-repo"; }
test_import_then_export_keeps_imported_chats() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_contains "$(mk_export "$r" 2>/dev/null)" "chats_total=3"; }
test_import_spaces()   { src; fx_new; r=$(fx_project "My Games/ws" repo); fx_chat "$r" live; mkdir "$HOME/dl dir"; cp "$PACK" "$HOME/dl dir/p.tar.gz"
                         assert_contains "$(mk_import "$HOME/dl dir/p.tar.gz" "$r" --session-id live)" "chats_added=2"; }
test_import_empty_pack() { src_empty; fx_new; r=$(fx_project ws); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live)
                         assert_contains "$out" "chats_added=0"; assert_contains "$out" "claude_md=absent"; assert_contains "$out" "memory_added=0"; }
test_import_refuses_symlinks() { fx_new; r=$(fx_project ws); fx_chat "$r" live; echo SECRET-TEXT > "$FX/secret.txt"
                         mkdir -p "$FX/pk/memkit-pack/chats/1"; printf 'format=1\nproject_id=x\n' > "$FX/pk/memkit-pack/manifest.txt"
                         printf '.\n' > "$FX/pk/memkit-pack/chats/1/group.txt"
                         ln -s "$FX/secret.txt" "$FX/pk/memkit-pack/chats/1/evil.jsonl"; ln -s "$FX/secret.txt" "$FX/pk/memkit-pack/CLAUDE.md"
                         tar -czf "$FX/evil.tar.gz" -C "$FX/pk" memkit-pack
                         assert_exit 2 mk_import "$FX/evil.tar.gz" "$r" --session-id live
                         assert_eq "" "$(grep -rl SECRET-TEXT "$r" "$CLAUDE_CONFIG_DIR" 2>/dev/null)"
                         assert_no_file "$(mk_projects_dir)/$(mk_slug "$r")/evil.jsonl"; }
test_import_side_files_complete_after_failed_copy() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         d="$(mk_projects_dir)/$(mk_slug "$r")"; mkdir -p "$d/s1/subagents"; echo partial > "$d/s1/subagents/a.jsonl.memkit-tmp"
                         mk_import "$PACK" "$r" --session-id live >/dev/null
                         mkdir -p "$FX/x"; tar -xzf "$PACK" -C "$FX/x"
                         cmp -s "$(find "$FX/x" -path '*s1/subagents/a.jsonl')" "$d/s1/subagents/a.jsonl" || fail "side file not the pack's bytes"
                         assert_no_file "$d/s1/subagents/a.jsonl.memkit-tmp"; }
test_import_merges_memory() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mkdir -p "$r/.claude/memory/promo"; echo LOCAL > "$r/.claude/memory/promo/recon.md"
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "memory_incoming=1"
                         assert_eq LOCAL "$(cat "$r/.claude/memory/promo/recon.md")"; assert_file "$r/.claude/memory/promo/recon.incoming.md"
                         assert_eq 1 "$(find "$r/.claude/memkit-backups" -path '*/memory/promo/recon.md' | wc -l | tr -d ' ')"
                         assert_eq 0 "$(find "$r/.claude/memkit-backups" -path '*/memory/memory/*' | wc -l | tr -d ' ')"; }
test_import_reports_local_version_and_account() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live)
                         assert_contains "$out" "local_claude_version=2.1.358"; assert_contains "$out" "local_account=acct-test"
                         assert_contains "$out" "pack_claude_version=2.1.358"; assert_contains "$out" "pack_account=acct-test"; }
test_import_local_version_empty_without_session() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r")
                         assert_eq "local_claude_version=" "$(printf '%s\n' "$out" | grep '^local_claude_version=')"
                         assert_eq "local_account=" "$(printf '%s\n' "$out" | grep '^local_account=')"; }
test_import_local_version_empty_when_absent() { src; fx_new; r=$(fx_project ws repo); d="$(mk_projects_dir)/$(mk_slug "$r")"
                         mkdir -p "$d"; printf '{"type":"user","cwd":"%s","sessionId":"live"}\n' "$r" > "$d/live.jsonl"
                         out=$(mk_import "$PACK" "$r" --session-id live)
                         assert_eq "local_claude_version=" "$(printf '%s\n' "$out" | grep '^local_claude_version=')"
                         assert_eq "local_account=" "$(printf '%s\n' "$out" | grep '^local_account=')"; }
test_import_other_project_prints_source_root() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_project_id "$r" >/dev/null
                         out=$(mk_import "$PACK" "$r" --session-id live 2>/dev/null); assert_contains "$out" "source_root=/"
                         assert_contains "$out" "/ws"; }
test_import_pack_with_outside_chat() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_chat_moved "$HOME" h1 "$r"; fx_side "$HOME" h1; fx_chat "$HOME" h2
                         k=$(mktemp -d "$MK_RUN_TMP/keep.XXXXXX"); p=$(mk_export "$r" --include-outside --out "$k" 2>/dev/null | sed -n 's/^pack=//p')
                         fx_new; r=$(fx_project place/ws); fx_chat "$r" live; d="$(mk_projects_dir)/$(mk_slug "$r")"
                         out=$(mk_import "$p" "$r" --session-id live); assert_contains "$out" "chats_added=2"
                         assert_file "$d/h1.jsonl"; assert_file "$d/h1/subagents/a.jsonl"; assert_no_file "$d/h2.jsonl"
                         assert_eq "" "$(find "$(mk_projects_dir)" -name h2.jsonl)"
                         assert_contains "$(mk_discover_chats "$r")" ".	$(mk_slug "$r")	all"; }
test_import_writes_imported_line_and_returns() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_contains "$(mk_record_list "$r" chats)" ".	$(mk_slug "$r")	imported"
                         assert_contains "$(mk_record_list "$r" chats)" "repo	$(mk_slug "$r")-repo	imported"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(tar -tzf "$p")
                         assert_contains "$l" "/s1.jsonl"; assert_contains "$l" "/s2.jsonl"; assert_contains "$out" "foreign_chats=0"; }
test_import_refuses_session_started_elsewhere() { src; fx_new; r=$(fx_project ws repo); fx_chat "$HOME" home1
                         mk_import "$PACK" "$r" --session-id home1 >/dev/null 2>"$FX/err"; rc=$?
                         assert_eq 4 "$rc"
                         assert_contains "$(cat "$FX/err")" "This session was not started in $r. Start Claude Code in $r and run the import again."
                         assert_no_file "$r/.claude"; assert_eq "" "$(find "$(mk_projects_dir)" -name 's1.jsonl' -o -name 's2.jsonl')"; }
# Import records the session ids it writes; such a chat is the project's own whatever its stamps say.
_near() { NEAR=$(mktemp -d "$MK_RUN_TMP/near.XXXXXX")
          fx_new; mkdir -p "$NEAR/my_game"; fx_chat "$NEAR/my_game" s1; fx_side "$NEAR/my_game" s1
          k=$(mktemp -d "$MK_RUN_TMP/keep.XXXXXX"); PACK=$(mk_export "$NEAR/my_game" --out "$k" 2>/dev/null | sed -n 's/^pack=//p')
          fx_new; mkdir -p "$NEAR/my-game"; r="$NEAR/my-game"; fx_chat "$r" live; d="$(mk_projects_dir)/$(mk_slug "$r")"; }
test_import_near_path_chat_returns() { _near
                         [ "$(mk_slug "$NEAR/my_game")" = "$(mk_slug "$r")" ] || fail "fixture: names differ"
                         mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_eq "s1" "$(mk_record_list "$r" imported-chat)"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p')
                         assert_contains "$(tar -tzf "$p")" "/s1.jsonl"; assert_contains "$out" "foreign_chats=0"
                         printf '{"cwd":"%s","sessionId":"look1"}\n' "$NEAR/my_game" > "$d/look1.jsonl"
                         out=$(mk_export "$r" 2>/dev/null); p=$(echo "$out" | sed -n 's/^pack=//p'); l=$(tar -tzf "$p")
                         assert_contains "$l" "/s1.jsonl"; assert_contains "$out" "foreign_chats=1"
                         case "$l" in *look1*) fail "native look-alike packed" ;; esac
                         mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_eq 1 "$(mk_record_list "$r" imported-chat | grep -c -x s1)"; }
test_import_without_session_records_ids() { _near
                         mk_import "$PACK" "$r" >/dev/null; assert_eq "s1" "$(mk_record_list "$r" imported-chat)"; }
test_import_conflict_not_recorded() { _near; echo '{"different":1}' > "$d/s1.jsonl"
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "chats_conflict=1"
                         assert_eq "" "$(mk_record_list "$r" imported-chat)"; }
test_import_records_disk_spelling() { src; fx_new; r=$(fx_project dst/ws repo); D="$(mk_projects_dir)/$(mk_slug "$HOME/DST/ws")"; mkdir -p "$D"
                         printf '{"cwd":"%s"}\n' "$HOME/DST/ws" > "$D/live.jsonl"
                         if [ -d "$(mk_projects_dir)/$(mk_slug "$r")" ]; then
                           mk_import "$PACK" "$r" >/dev/null
                           assert_contains "$(mk_record_list "$r" chats)" ".	${D##*/}	imported"
                           assert_eq 1 "$(mk_discover_chats "$r" | grep -c "^\.	")"
                         fi; }

# Task 13 (F1): import refuses the home folder, or a folder above it, and writes nothing.
test_import_refuses_home() { src; p=$PACK; fx_new; fx_chat "$HOME" live; ln -s "$HOME" "$FX/homelink"
                         before=$( ( cd "$FX" && find . | LC_ALL=C sort ) | cksum )
                         for d in "$HOME" "$FX" "$FX/homelink"; do
                           out=$(mk_import "$p" "$d" --session-id live 2>"$MK_RUN_TMP/err.$$"); rc=$?
                           assert_eq 2 "$rc"; assert_eq "" "$out"
                           assert_eq "The home folder cannot be a memkit project. Use the project's own folder." "$(cat "$MK_RUN_TMP/err.$$")"
                         done
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" import "$p" "$HOME"
                         assert_eq "$before" "$( ( cd "$FX" && find . | LC_ALL=C sort ) | cksum )"; }

# Task 13 (F4): the pack is written and read through stdout/stdin, so a path with a ":" (C:/...) is never given
# to tar as a file name. _gnu_tar acts as GNU tar does with such a name (it reads "host:file" as a remote host).
_gnu_tar() { local a; for a in "$@"; do case "$a" in *:*) echo "tar: Cannot connect to ${a%%:*}: resolve failed" >&2; return 2 ;; esac; done; command tar "$@"; }
test_pack_path_with_colon_round_trips() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; fx_memory "$r" promo recon; mkdir -p "$FX/o:ut"
                         tar() { _gnu_tar "$@"; }
                         out=$(mk_export "$r" --out "$FX/o:ut" 2>"$FX/err"); rc=$?; assert_eq 0 "$rc"
                         p=$(echo "$out" | sed -n 's/^pack=//p'); assert_file "$p"; cp "$p" "$FX/a:b.tar.gz"
                         fx_new; r=$(fx_project place/ws); fx_chat "$r" live; cp "$p" "$FX/a:b.tar.gz"
                         out=$(mk_import "$FX/a:b.tar.gz" "$r" --session-id live --other-project-ok 2>"$FX/err"); rc=$?; assert_eq 0 "$rc"
                         assert_contains "$out" "chats_added=1"; assert_file "$r/.claude/memory/promo/recon.md"; unset -f tar; }
test_export_failed_tar_leaves_no_pack() { fx_new; r=$(fx_project ws); fx_chat "$r" s1; mkdir -p "$FX/o"
                         tar() { echo "tar: disk full" >&2; return 1; }
                         out=$(mk_export "$r" --out "$FX/o" 2>"$FX/err"); rc=$?; unset -f tar
                         [ "$rc" -ne 0 ] || fail "expected non-zero exit"; assert_eq "" "$out"
                         assert_contains "$(cat "$FX/err")" "no pack written"; assert_eq "" "$(find "$FX/o" -type f)"; }
test_import_unreadable_pack_shows_tar_message() { fx_new; r=$(fx_project ws); fx_chat "$r" live; echo "not a pack" > "$FX/bad.tar.gz"
                         out=$(mk_import "$FX/bad.tar.gz" "$r" --session-id live 2>"$FX/err"); rc=$?
                         assert_eq 2 "$rc"; assert_eq "" "$out"
                         assert_contains "$(cat "$FX/err")" "memkit: this is not a memkit pack, or it cannot be read: $FX/bad.tar.gz"
                         [ "$(grep -c . "$FX/err")" -ge 2 ] || fail "tar's own message not shown: $(cat "$FX/err")"
                         assert_eq "memkit:" "$(tail -n 1 "$FX/err" | cut -d' ' -f1)"; assert_no_file "$r/.claude"; }

# Task 13 (F6): with no --session-id, import looks for the hidden folder that holds a chat started in the root
# (as under Git Bash, where the rebuilt name -c-Users-... is not Claude Code's C--Users-...).
test_import_no_session_finds_folder_by_start() { src; p=$PACK; fx_new; r=$(fx_project ws repo); d="$(mk_projects_dir)/C--odd-name"; mkdir -p "$d"
                         printf '{"cwd":"%s","sessionId":"live"}\n' "$r" > "$d/live.jsonl"
                         out=$(mk_import "$p" "$r" --other-project-ok 2>"$FX/err"); rc=$?; assert_eq 0 "$rc"
                         assert_contains "$out" "chats_added=2"; assert_file "$d/s1.jsonl"; assert_file "$d-repo/s2.jsonl"
                         assert_no_file "$(mk_projects_dir)/$(mk_slug "$r")"; }
test_import_no_session_prefers_slug_of_several() { src; p=$PACK; fx_new; r=$(fx_project ws repo); d="$(mk_projects_dir)/C--odd-name"; mkdir -p "$d"
                         printf '{"cwd":"%s","sessionId":"live"}\n' "$r" > "$d/live.jsonl"; fx_chat "$r" live2
                         out=$(mk_import "$p" "$r" --other-project-ok 2>/dev/null); assert_contains "$out" "chats_added=2"
                         assert_file "$(mk_projects_dir)/$(mk_slug "$r")/s1.jsonl"; assert_no_file "$d/s1.jsonl"; }
test_import_no_session_several_folders_exits_4() { src; p=$PACK; fx_new; r=$(fx_project ws repo)
                         for n in C--one C--two; do mkdir -p "$(mk_projects_dir)/$n"; printf '{"cwd":"%s"}\n' "$r" > "$(mk_projects_dir)/$n/a.jsonl"; done
                         mk_import "$p" "$r" --other-project-ok >/dev/null 2>"$FX/err"; rc=$?; assert_eq 4 "$rc"
                         assert_contains "$(cat "$FX/err")" "C--one"; assert_contains "$(cat "$FX/err")" "C--two"
                         assert_no_file "$r/.claude"; assert_eq "" "$(find "$(mk_projects_dir)" -name s1.jsonl)"; }
# A chat that only worked in the root (started elsewhere) does not make a folder the root's.
test_import_no_session_ignores_chat_started_elsewhere() { src; p=$PACK; fx_new; r=$(fx_project ws repo); fx_chat_moved "$HOME" h1 "$r"
                         assert_exit 4 mk_import "$p" "$r" --other-project-ok; assert_no_file "$r/.claude"; }

# Task 13 (F11): a set-aside CLAUDE.md copy is never written over. An older CLAUDE.md.incoming survives a second
# import; a different incoming file goes to CLAUDE.md.2.incoming (then .3.); the same one is left as it is.
_claude_pack() { local d k; fx_new; d=$(fx_project ws); fx_chat "$d" s1; printf '%s\n' "$1" > "$d/CLAUDE.md"; k=$(mktemp -d "$MK_RUN_TMP/keep.XXXXXX")
                 mk_export "$d" --out "$k" 2>/dev/null | sed -n 's/^pack=//p'; }
test_import_keeps_older_claude_md_incoming() { p1=$(_claude_pack "pack one"); p2=$(_claude_pack "pack two"); p3=$(_claude_pack "pack three")
                         fx_new; r=$(fx_project ws); fx_chat "$r" live; echo local > "$r/CLAUDE.md"
                         out=$(mk_import "$p1" "$r" --session-id live --other-project-ok); assert_contains "$out" "claude_md=incoming"
                         assert_contains "$out" "claude_md_incoming=CLAUDE.md.incoming"; assert_eq "pack one" "$(cat "$r/CLAUDE.md.incoming")"
                         out=$(mk_import "$p2" "$r" --session-id live --other-project-ok); assert_contains "$out" "claude_md_incoming=CLAUDE.md.2.incoming"
                         assert_eq "pack one" "$(cat "$r/CLAUDE.md.incoming")"; assert_eq "pack two" "$(cat "$r/CLAUDE.md.2.incoming")"
                         out=$(mk_import "$p2" "$r" --session-id live --other-project-ok); assert_contains "$out" "claude_md_incoming=CLAUDE.md.2.incoming"
                         assert_no_file "$r/CLAUDE.md.3.incoming"
                         out=$(mk_import "$p1" "$r" --session-id live --other-project-ok); assert_contains "$out" "claude_md_incoming=CLAUDE.md.incoming"
                         out=$(mk_import "$p3" "$r" --session-id live --other-project-ok); assert_contains "$out" "claude_md_incoming=CLAUDE.md.3.incoming"
                         assert_eq "pack three" "$(cat "$r/CLAUDE.md.3.incoming")"; assert_eq local "$(cat "$r/CLAUDE.md")"
                         out=$(mk_resolve_incoming "$r" "$r/CLAUDE.md.2.incoming") || fail "resolve refused CLAUDE.md.2.incoming"
                         assert_no_file "$r/CLAUDE.md.2.incoming"; assert_contains "$out" "/resolved/CLAUDE.md.2.incoming"; }
test_import_claude_md_incoming_key_empty_otherwise() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_contains "$out" "claude_md=copied"
                         assert_eq "claude_md_incoming=" "$(printf '%s\n' "$out" | grep '^claude_md_incoming=')"; }

# Task 13: import prints backup_dir: the backups folder when a backup was made, else empty.
test_import_backup_dir_when_chat_replaced() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         d="$(mk_projects_dir)/$(mk_slug "$r")"; head -1 "$SRC_S1_COPY" > "$d/s1.jsonl"
                         out=$(mk_import "$PACK" "$r" --session-id live); b=$(printf '%s\n' "$out" | sed -n 's/^backup_dir=//p')
                         [ -n "$b" ] || fail "no backup_dir"; assert_file "$b/$(mk_slug "$r")/s1.jsonl"; }
test_import_backup_dir_when_memory_backed_up() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; mkdir -p "$r/.claude/memory"; echo x > "$r/.claude/memory/x.md"
                         out=$(mk_import "$PACK" "$r" --session-id live); b=$(printf '%s\n' "$out" | sed -n 's/^backup_dir=//p')
                         [ -n "$b" ] || fail "no backup_dir"; assert_file "$b/memory/x.md"; }
test_import_backup_dir_empty_without_backup() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live); assert_eq "backup_dir=" "$(printf '%s\n' "$out" | grep '^backup_dir=')"
                         assert_no_file "$r/.claude/memkit-backups"; }
# Task 13: a backup name already taken is never written over; the next free name is used.
test_import_chat_backup_takes_free_name() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live; s=$(mk_slug "$r")
                         d="$(mk_projects_dir)/$s"; head -1 "$SRC_S1_COPY" > "$d/s1.jsonl"; b="$r/.claude/memkit-backups/20260101-000000/$s"
                         mkdir -p "$b"; echo first > "$b/s1.jsonl"; echo second > "$b/s1.jsonl.$$"
                         MEMKIT_STAMP=20260101-000000 mk_import "$PACK" "$r" --session-id live >/dev/null
                         assert_eq first "$(cat "$b/s1.jsonl")"; assert_eq second "$(cat "$b/s1.jsonl.$$")"
                         assert_eq "$(head -1 "$SRC_S1_COPY")" "$(cat "$b/s1.jsonl.1")"; }
test_memory_merge_backup_takes_free_name() { fx_new; mkdir -p "$FX/in" "$FX/mem" "$FX/bk/memory" "$FX/bk/memory.$$"
                         echo new > "$FX/in/a.md"; echo local > "$FX/mem/a.md"; echo one > "$FX/bk/memory/a.md"; echo two > "$FX/bk/memory.$$/a.md"
                         mk_memory_merge "$FX/in" "$FX/mem" "$FX/bk" >/dev/null
                         assert_eq one "$(cat "$FX/bk/memory/a.md")"; assert_eq two "$(cat "$FX/bk/memory.$$/a.md")"
                         assert_eq local "$(cat "$FX/bk/memory.1/a.md")"; }
# Task 13 (F13): --group-map g=skip leaves the group's chats out and reports it.
test_import_group_map_skip_reported() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         out=$(mk_import "$PACK" "$r" --session-id live --group-map repo=skip)
                         assert_contains "$out" "skipped_groups=repo"; assert_contains "$out" "chats_added=1"; assert_contains "$out" "pending_groups="
                         assert_no_file "$(mk_projects_dir)/$(mk_slug "$r")-repo/s2.jsonl"
                         assert_eq "" "$(mk_record_list "$r" chats | grep '^repo	')"; }
test_import_skipped_groups_empty_otherwise() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" live
                         assert_eq "skipped_groups=" "$(mk_import "$PACK" "$r" --session-id live | grep '^skipped_groups=')"; }
# Task 13 (F13): a pack with a ".." member or an absolute-path member is refused, and nothing changes.
# _bad_pack <kind> <out>: builds a pack whose extra member is ../evil.txt (dotdot) or an absolute path (abs).
_bad_pack() { local d="$FX/bad-$1"; rm -rf "$d"; mkdir -p "$d/memkit-pack/chats/1"; printf 'format=1\nproject_id=x\n' > "$d/memkit-pack/manifest.txt"
              printf '.\n' > "$d/memkit-pack/chats/1/group.txt"; echo '{"cwd":"x"}' > "$d/memkit-pack/chats/1/c1.jsonl"; echo EVIL-TEXT > "$d/evil.txt"
              case "$1" in
                dotdot) ( cd "$d/memkit-pack" && tar -czPf "$2" manifest.txt chats ../evil.txt ) 2>/dev/null ;;
                abs) tar -czPf "$2" -C "$d" memkit-pack "$d/evil.txt" 2>/dev/null ;;
              esac
              case "$1" in dotdot) tar -tzf "$2" 2>/dev/null | grep -qx '\.\./evil\.txt' ;; abs) tar -tzf "$2" 2>/dev/null | grep -q '^/.*evil\.txt$' ;; esac; }
_bad_pack_refused() { fx_new; r=$(fx_project ws); fx_chat "$r" live
                      if ! _bad_pack "$1" "$FX/bad.tar.gz"; then echo "  skipped: this machine's tar cannot make a pack with a $1 member" >&2; return 0; fi
                      before=$( { cd "$HOME" && find . -exec ls -ld {} + ; cd "$CLAUDE_CONFIG_DIR" && find . -exec ls -ld {} + ; } | LC_ALL=C sort | cksum)
                      err=$(mk_import "$FX/bad.tar.gz" "$r" --session-id live 2>&1 >/dev/null); rc=$?
                      assert_eq 2 "$rc"; assert_contains "$err" "unsafe"
                      assert_eq "$before" "$( { cd "$HOME" && find . -exec ls -ld {} + ; cd "$CLAUDE_CONFIG_DIR" && find . -exec ls -ld {} + ; } | LC_ALL=C sort | cksum)"; }
test_import_refuses_dotdot_member() { _bad_pack_refused dotdot; }
test_import_refuses_absolute_member() { _bad_pack_refused abs; }

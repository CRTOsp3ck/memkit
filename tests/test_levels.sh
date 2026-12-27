# The "Script only" level: no Claude, no session id, memory conflicts left for later.
# Uses src/$PACK from tests/lib/fixtures.sh.
test_script_only_round_trip() { src; fx_new; r=$(fx_project ws repo); fx_chat "$r" started-once; fx_memory "$r" promo recon "local text"
                         out=$(bash "$ROOT/scripts/memkit.sh" import "$PACK" "$r" --other-project-ok)
                         assert_contains "$out" "chats_added=2"; assert_contains "$out" "memory_incoming=1"
                         assert_file "$r/.claude/memory/promo/recon.incoming.md"; }
# The wording must match the message printed by scripts/lib/unpack.sh.
test_script_only_fresh_device_message() { src; fx_new; r=$(fx_project ws repo)
                         err=$(bash "$ROOT/scripts/memkit.sh" import "$PACK" "$r" 2>&1 >/dev/null || true)
                         assert_contains "$err" "Start Claude once in $r"; }

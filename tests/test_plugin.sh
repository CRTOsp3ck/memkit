# show, user-setting, find-root: reading the plugin's files, one user setting and the project root
# through the script, so the skills need no Read outside the project.
MKS() { bash "$ROOT/scripts/memkit.sh" "$@"; }

test_show_prints_each_file_exactly() { fx_new
                         for n in templates/map.md templates/MEMORY-header.md skills/setup/SKILL.md skills/export/SKILL.md \
                                  skills/import/SKILL.md skills/review/SKILL.md; do
                           ( cd / && MKS show "$n" ) > "$FX/out" 2>"$FX/err" || fail "show $n failed"
                           cmp -s "$FX/out" "$ROOT/$n" || fail "show $n differs from the file"
                           assert_eq "" "$(cat "$FX/err")"
                         done; }
test_show_refuses_other_names() { fx_new
                         for n in README.md ../README.md templates/../README.md skills/../templates/map.md skills/other/SKILL.md \
                                  templates/map.md/.. scripts/memkit.sh "" "/$ROOT/templates/map.md" "templates/*"; do
                           assert_exit 2 MKS show "$n"
                           assert_contains "$(MKS show "$n" 2>&1 >/dev/null)" "usage: memkit.sh show"
                           assert_eq "" "$(MKS show "$n" 2>/dev/null)"
                         done
                         assert_exit 2 MKS show; assert_exit 2 MKS show templates/map.md templates/map.md; }

_settings() { printf '%s\n' "$1" > "$CLAUDE_CONFIG_DIR/settings.json"; }
test_user_setting_present_key() { fx_new
                         _settings '{
  "cleanupPeriodDays": 90,
  "permissions": {
    "allow": [],
    "blockReadsOutsideWorkingDirectories": true
  },
  "autoMemoryDirectory": "/a/b c/.claude/memory"
}'
                         assert_eq "cleanupPeriodDays=90" "$(MKS user-setting cleanupPeriodDays)"
                         assert_eq "blockReadsOutsideWorkingDirectories=true" "$(MKS user-setting blockReadsOutsideWorkingDirectories)"
                         assert_eq "autoMemoryDirectory=/a/b c/.claude/memory" "$(MKS user-setting autoMemoryDirectory)"
                         _settings '{ "model": "x", "cleanupPeriodDays": 7 }'
                         assert_eq "cleanupPeriodDays=7" "$(MKS user-setting cleanupPeriodDays)"; }
test_user_setting_absent_key() { fx_new; _settings '{ "model": "x" }'
                         out=$(MKS user-setting cleanupPeriodDays) || fail "exit not 0"; assert_eq "cleanupPeriodDays=" "$out"; }
test_user_setting_absent_file() { fx_new; assert_no_file "$CLAUDE_CONFIG_DIR/settings.json"
                         out=$(MKS user-setting autoMemoryDirectory) || fail "exit not 0"; assert_eq "autoMemoryDirectory=" "$out"
                         assert_no_file "$CLAUDE_CONFIG_DIR/settings.json"; }
test_user_setting_disallowed_key() { fx_new; _settings '{ "model": "x", "env": { "TOKEN": "secret" } }'
                         for k in model TOKEN env "" cleanupperioddays '"model"' 'cleanupPeriodDays.*'; do
                           assert_exit 2 MKS user-setting "$k"; assert_eq "" "$(MKS user-setting "$k" 2>/dev/null)"
                         done
                         assert_exit 2 MKS user-setting; assert_exit 2 MKS user-setting cleanupPeriodDays autoMemoryDirectory; }
test_user_setting_quotes_and_comma() { fx_new
                         _settings '{
  "autoMemoryDirectory": "/w s/x, y/.claude/memory",
  "cleanupPeriodDays": "45",
  "blockReadsOutsideWorkingDirectories": false,
}'
                         assert_eq "autoMemoryDirectory=/w s/x, y/.claude/memory" "$(MKS user-setting autoMemoryDirectory)"
                         assert_eq "cleanupPeriodDays=45" "$(MKS user-setting cleanupPeriodDays)"
                         assert_eq "blockReadsOutsideWorkingDirectories=false" "$(MKS user-setting blockReadsOutsideWorkingDirectories)"
                         _settings '{ "autoMemoryDirectory": "C:\\Users\\a \"q\"\\ws\\.claude\\memory" }'
                         assert_eq 'autoMemoryDirectory=C:\Users\a "q"\ws\.claude\memory' "$(MKS user-setting autoMemoryDirectory)"; }
test_user_setting_reads_config_dir() { fx_new; _settings '{ "cleanupPeriodDays": 12 }'
                         assert_eq "cleanupPeriodDays=12" "$(mk_user_setting cleanupPeriodDays)"
                         unset CLAUDE_CONFIG_DIR; mkdir -p "$HOME/.claude"; printf '{ "cleanupPeriodDays": 34 }\n' > "$HOME/.claude/settings.json"
                         assert_eq "cleanupPeriodDays=34" "$(mk_user_setting cleanupPeriodDays)"; }
test_cleanup_period_shares_the_reader() { fx_new; _settings '{ "cleanupPeriodDays": "60", }'
                         assert_eq 60 "$(_mk_u_cleanup_period)"
                         _settings '{ "cleanupPeriodDays": "soon" }'; assert_eq 30 "$(_mk_u_cleanup_period)"
                         rm -f "$CLAUDE_CONFIG_DIR/settings.json"; assert_eq 30 "$(_mk_u_cleanup_period)"; }

# find-root: the project root for a session started in <start>.
_pointer() { mkdir -p "$1/.claude"; printf '{\n  "permissions": { "allow": [] },\n  "autoMemoryDirectory": "%s"\n}\n' "$2" > "$1/.claude/settings.local.json"; }
test_find_root_no_settings_file() { fx_new; r=$(fx_project ws repo)
                         assert_eq "root=$r/repo
source=start" "$(MKS find-root "$r/repo")"
                         assert_no_file "$r/repo/.claude"; }
test_find_root_pointer_to_memory_folder() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "root=$r
source=pointer" "$(MKS find-root "$r/repo")"
                         _pointer "$r" "$r/.claude/memory"
                         assert_eq "root=$r
source=pointer" "$(MKS find-root "$r/")"; }
test_find_root_pointer_to_missing_folder() { fx_new; r=$(fx_project ws repo); _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "root=$r/repo
source=start" "$(MKS find-root "$r/repo")"; }
test_find_root_pointer_not_memory_folder() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/notes" "$r/.claude/memory/x"
                         _pointer "$r/repo" "$r/notes"
                         assert_eq "root=$r/repo
source=start" "$(MKS find-root "$r/repo")"
                         _pointer "$r/repo" "$r/.claude/memory/x"
                         assert_eq "root=$r/repo
source=start" "$(MKS find-root "$r/repo")"; }
test_find_root_tilde_value() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "~/ws/.claude/memory"
                         assert_eq "root=$HOME/ws
source=pointer" "$(MKS find-root "$r/repo")"; }
test_find_root_spaces() { fx_new; r=$(fx_project "my ws" "re po"); mkdir -p "$r/.claude/memory"
                         assert_eq "root=$r/re po
source=start" "$(MKS find-root "$r/re po")"
                         _pointer "$r/re po" "$r/.claude/memory"
                         assert_eq "root=$r
source=pointer" "$(MKS find-root "$r/re po")"; }
test_find_root_refuses() { fx_new; assert_exit 2 MKS find-root; assert_exit 2 MKS find-root "$FX/nope"; assert_exit 2 MKS find-root a b; }

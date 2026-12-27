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

# find-root: the project root for a session started in <start>. Paths are compared in the form `cd && pwd` gives.
_pointer() { mkdir -p "$1/.claude"; printf '{\n  "permissions": { "allow": [] },\n  "autoMemoryDirectory": "%s"\n}\n' "$2" > "$1/.claude/settings.local.json"; }
_c() { ( cd -- "$1" && pwd ); }
_fr() { printf 'root=%s\nsource=%s' "$1" "$2"; }
FR() { MKS find-root "$@" | grep -v -e "^start=" -e "^start_in_root=" -e "^root_is_home=" -e "^memory_setting="; }
test_find_root_no_settings_file() { fx_new; r=$(fx_project ws repo)
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"
                         assert_no_file "$r/repo/.claude"; }
test_find_root_pointer_to_memory_folder() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r/repo")"
                         _pointer "$r" "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r/")"; }
test_find_root_pointer_to_missing_folder() { fx_new; r=$(fx_project ws repo); _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"; }
test_find_root_pointer_not_memory_folder() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/notes" "$r/.claude/memory/x"
                         _pointer "$r/repo" "$r/notes"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"
                         _pointer "$r/repo" "$r/.claude/memory/x"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"; }
test_find_root_tilde_value() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "~/ws/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r/repo")"; }
test_find_root_spaces() { fx_new; r=$(fx_project "my ws" "re po"); mkdir -p "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r/re po")" start)" "$(FR "$r/re po")"
                         _pointer "$r/re po" "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r/re po")"; }
test_find_root_refuses() { fx_new; assert_exit 2 MKS find-root; assert_exit 2 MKS find-root "$FX/nope"; assert_exit 2 MKS find-root a b; }

# Fix round 1: only absolute values count, the root is printed in its plain form, and never the home folder or above.
test_find_root_relative_value_ignored() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "../.claude/memory"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$( cd "$r/repo" && FR "$r/repo")"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$( cd / && FR "$r/repo")"
                         _pointer "$r/repo" ".claude/memory"; mkdir -p "$r/repo/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$( cd "$r/repo" && FR "$r/repo")"; }
test_find_root_dotdot_value() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "$r/repo/../.claude/memory"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r/repo")"
                         _pointer "$r" "$r/repo/../.claude/memory/"
                         assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$r")"; }
test_find_root_start_normalised() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r" "$r/.claude/memory"
                         for s in "$r/" "$r/." "$r/repo/.." "$r//"; do
                           assert_eq "$(_fr "$(_c "$r")" pointer)" "$(FR "$s")"
                         done
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo/./")"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(cd "$r" && FR repo)"; }
test_find_root_symlinked_start_keeps_its_spelling() { fx_new; r=$(fx_project ws); mkdir -p "$r/.claude/memory"; ln -s "$r" "$HOME/link"
                         _pointer "$r" "$r/.claude/memory"
                         assert_eq "$(_fr "$(_c "$HOME/link")" pointer)" "$(FR "$HOME/link")"; }
test_find_root_never_home_or_above() { fx_new; mkdir -p "$HOME/.claude/memory" "$FX/.claude/memory"; r=$(fx_project ws repo)
                         for v in "~/.claude/memory" "$HOME/.claude/memory" "$HOME/./.claude/memory" "$FX/.claude/memory" "$HOME/../.claude/memory" "/.claude/memory"; do
                           _pointer "$r/repo" "$v"
                           assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"
                         done
                         ln -s "$HOME" "$FX/homelink"; _pointer "$r/repo" "$FX/homelink/.claude/memory"
                         assert_eq "$(_fr "$(_c "$r/repo")" start)" "$(FR "$r/repo")"
                         _pointer "$HOME" "$HOME/.claude/memory"
                         assert_eq "$(_fr "$(_c "$HOME")" start)" "$(FR "$HOME")"; }
# find-root also prints start=<the start folder in plain full form>, so a skill can offer it as the project, and
# start_in_root=yes|no: whether the start folder is the root or inside it (the shared inside test).
test_find_root_prints_start() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "root=$(_c "$r")
start=$(_c "$r/repo")
source=pointer
start_in_root=yes
root_is_home=no" "$(MKS find-root "$r/repo/./" | grep -v "^memory_setting=")"
                         mkdir -p "$r/x y"
                         assert_eq "root=$(_c "$r/x y")
start=$(_c "$r/x y")
source=start
start_in_root=yes
root_is_home=no" "$(cd "$r" && MKS find-root "x y/" | grep -v "^memory_setting=")"
                         ln -s "$r" "$HOME/link"; _pointer "$r" "$r/.claude/memory"
                         assert_eq "root=$(_c "$HOME/link")
start=$(_c "$HOME/link")
source=pointer
start_in_root=yes
root_is_home=no" "$(MKS find-root "$HOME/link" | grep -v "^memory_setting=")"; }
_sir() { MKS find-root "$1" | sed -n 's/^start_in_root=//p'; }
test_find_root_start_in_root() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory" "$r/plain/sub"
                         _pointer "$r" "$r/.claude/memory"; assert_eq yes "$(_sir "$r")"
                         _pointer "$r/repo" "$r/.claude/memory"; assert_eq yes "$(_sir "$r/repo")"
                         _pointer "$r/plain/sub" "$r/.claude/memory"; assert_eq yes "$(_sir "$r/plain/sub")"
                         c=$(fx_project ws-copy); _pointer "$c" "$r/.claude/memory"
                         assert_eq "root=$(_c "$r")" "$(MKS find-root "$c" | sed -n 1p)"; assert_eq no "$(_sir "$c")"
                         assert_eq yes "$(_sir "$HOME")"; assert_eq yes "$(_sir "$c/..")"
                         ln -s "$r" "$HOME/link"; assert_eq "root=$(_c "$r")" "$(MKS find-root "$HOME/link/repo" | sed -n 1p)"
                         assert_eq yes "$(_sir "$HOME/link/repo")"
                         if [ -d "$HOME/WS/repo" ]; then assert_eq yes "$(_sir "$HOME/WS/repo")"; fi; }
# Fix round 3: a start reached through a symlink to a folder inside the root is inside it (judged by physical paths).
test_find_root_symlink_start_inside_root() { fx_new; r=$(fx_project ws); mkdir -p "$r/.claude/memory" "$r/a/b/repo" "$r/plain"
                         _pointer "$r/a/b/repo" "$r/.claude/memory"; ln -s "$r/a/b/repo" "$HOME/replink"
                         out=$(MKS find-root "$HOME/replink" | grep -v "^memory_setting=")
                         assert_eq "root=$(_c "$r")
start=$(_c "$HOME/replink")
source=pointer
start_in_root=yes
root_is_home=no" "$out"
                         _pointer "$r/plain" "$r/.claude/memory"; ln -s "$r/plain" "$HOME/plainlink"
                         assert_eq yes "$(_sir "$HOME/plainlink")"; assert_eq "start=$(_c "$HOME/plainlink")" "$(MKS find-root "$HOME/plainlink" | sed -n 2p)"; }
test_find_root_start_in_root_pins() { fx_new; r=$(fx_project ws); mkdir -p "$r/.claude/memory" "$r/backup/copy"
                         _pointer "$r/backup/copy" "$r/.claude/memory"; assert_eq yes "$(_sir "$r/backup/copy")"
                         p=$(fx_project p); mkdir -p "$p/sub/.claude/memory"; _pointer "$p" "$p/sub/.claude/memory"
                         assert_eq "root=$(_c "$p/sub")" "$(MKS find-root "$p" | sed -n 1p)"; assert_eq no "$(_sir "$p")"
                         w=$(fx_project ws2); _pointer "$w" "$r/.claude/memory"; assert_eq no "$(_sir "$w")"; }

# Task 13 (F1): find-root prints root_is_home=yes|no, judged by the shared home test (normalised, and -ef).
_rih() { MKS find-root "$1" | sed -n 's/^root_is_home=//p'; }
test_find_root_root_is_home() { fx_new; r=$(fx_project ws repo)
                         assert_eq yes "$(_rih "$HOME")"; assert_eq yes "$(_rih "$HOME/")"; assert_eq yes "$(_rih "$FX")"; assert_eq yes "$(_rih /)"
                         assert_eq no "$(_rih "$r")"; assert_eq no "$(_rih "$r/repo")"
                         ln -s "$HOME" "$FX/homelink"; assert_eq yes "$(_rih "$FX/homelink")"
                         ln -s "$FX" "$r/up"; assert_eq yes "$(_rih "$r/up")"
                         assert_eq 1 "$(MKS find-root "$r" | grep -c '^root_is_home=')"; }
# A session started in the home folder (or above) is never a project's session: a pointer there is not read.
test_find_root_home_start_ignores_pointer() { fx_new; r=$(fx_project ws); mkdir -p "$r/.claude/memory"; _pointer "$HOME" "$r/.claude/memory"
                         assert_eq "root=$(_c "$HOME")
start=$(_c "$HOME")
source=start
start_in_root=yes
root_is_home=yes" "$(MKS find-root "$HOME" | grep -v '^memory_setting=')"
                         _pointer "$r" "$r/.claude/memory"; assert_eq "root=$(_c "$r")" "$(MKS find-root "$r" | sed -n 1p)"; }

# Task 13: the dispatcher runs only its public commands (those the skills, the README and the CLI tests use).
MK_PUBLIC="add-area backup check-drift child-repos discover export find-root git-exclude hidden-memory hidden-memory-todo import init-memory mark-reviewed mark-sorted memory-find move-memory outside-chats project-id projects-dir resolve-incoming review-list show user-setting"
test_dispatcher_runs_public_commands() { fx_new
                         for c in $MK_PUBLIC; do
                           ( cd "$FX" && MKS "$c" ) >/dev/null 2>"$FX/err"
                           case "$(cat "$FX/err")" in *"unknown command"*) fail "public command refused: $c" ;; esac
                         done
                         assert_eq "$(mk_projects_dir)" "$(MKS projects-dir)"; }
test_dispatcher_refuses_internal_commands() { fx_new; r=$(fx_project ws); fx_chat "$HOME/other" o1
                         for c in record-add record-list record-file memory-merge memory-move json-value slug norm-path rel-path abs-path \
                                  find-session-dir discover-chats export-run import-run inside-rel folder-files hm-todo "" "-" "--help"; do
                           out=$( ( cd "$FX" && MKS "$c" "$r" chats . "$(mk_slug "$HOME/other")" imported ) 2>"$FX/err" ); rc=$?
                           assert_eq 2 "$rc"; assert_eq "" "$out"; assert_contains "$(cat "$FX/err")" "usage: memkit.sh <command>"
                         done
                         assert_no_file "$r/.claude"; assert_exit 2 MKS; }

# Task 13 (F5): find-root prints memory_setting=<root>/.claude/memory in the form the system's own programs use:
# from `pwd -W` or `cygpath -m` where they work (Git Bash), else unchanged (macOS, Linux).
_ms() { MKS find-root "$@" | sed -n 's/^memory_setting=//p'; }
test_find_root_memory_setting_unchanged_here() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"
                         assert_eq "$(_c "$r/repo")/.claude/memory" "$(_ms "$r/repo")"
                         _pointer "$r/repo" "$r/.claude/memory"; assert_eq "$(_c "$r")/.claude/memory" "$(_ms "$r/repo")"
                         assert_eq 6 "$(MKS find-root "$r/repo" | grep -c .)"
                         assert_eq "memory_setting=$(_c "$r")/.claude/memory" "$(MKS find-root "$r/repo" | sed -n 6p)"; }
# Where `pwd -W` does not work (bash 3.2 here), cygpath -m is asked; a stand-in cygpath shows the value is used.
test_find_root_memory_setting_from_cygpath() { fx_new; r=$(fx_project ws); mkdir -p "$FX/bin"
                         printf '#!/bin/sh\n[ "$1" = -m ] && [ "$2" = -- ] || exit 1\nprintf "C:/msys64%%s\\n" "$3"\n' > "$FX/bin/cygpath"; chmod +x "$FX/bin/cygpath"
                         assert_eq "C:/msys64$(_c "$r")/.claude/memory" "$(PATH="$FX/bin:$PATH" _ms "$r")"
                         printf '#!/bin/sh\nexit 1\n' > "$FX/bin/cygpath"; assert_eq "$(_c "$r")/.claude/memory" "$(PATH="$FX/bin:$PATH" _ms "$r")"; }
# The pointer value's string handling (a value that resolves only on Windows cannot be made honestly on a Mac).
_pb() { _mk_pointer_base_into "$1" && printf '%s|%s' "$MK_R" "$MK_V"; }
test_pointer_base_string_forms() { fx_new
                         assert_eq 'C:\Users\a\ws|C:\Users\a\ws\.claude\memory' "$(_pb 'C:\Users\a\ws\.claude\memory')"
                         assert_eq 'C:/Users/a/ws|C:/Users/a/ws/.claude/memory' "$(_pb 'C:/Users/a/ws/.claude/memory/')"
                         assert_eq 'C:\Users\a b\ws|C:\Users\a b\ws\.claude\memory' "$(_pb 'C:\Users\a b\ws\.claude\memory')"
                         assert_eq 'c:/x|c:/x/.claude/memory' "$(_pb 'c:/x/.claude/memory')"
                         assert_eq '/a/b|/a/b/.claude/memory' "$(_pb '/a/b/.claude/memory//')"
                         assert_eq "$HOME/ws|$HOME/ws/.claude/memory" "$(_pb '~/ws/.claude/memory')"
                         for v in "" "ws/.claude/memory" ".claude/memory" "/a/b/.claude/memory/x" "/a/b/memory" 'C:ws\.claude\memory' "C:/.claude/memories" "~x/.claude/memory"; do
                           assert_exit 1 _mk_pointer_base_into "$v"
                         done; }
# find-root <folder> --named: the folder is the root as named; the pointer rule is not used. All lines are its own.
test_find_root_named() { fx_new; r=$(fx_project ws repo); mkdir -p "$r/.claude/memory"; _pointer "$r/repo" "$r/.claude/memory"
                         assert_eq "root=$(_c "$r/repo")
start=$(_c "$r/repo")
source=start
start_in_root=yes
root_is_home=no
memory_setting=$(_c "$r/repo")/.claude/memory" "$(MKS find-root "$r/repo/" --named)"
                         assert_eq "root_is_home=yes" "$(MKS find-root "$HOME" --named | grep '^root_is_home=')"
                         assert_exit 2 MKS find-root "$r" --other; assert_exit 2 MKS find-root --named; assert_exit 2 MKS find-root "$FX/nope" --named; }

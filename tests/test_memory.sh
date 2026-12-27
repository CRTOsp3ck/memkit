# Tests for memory.sh. m = the project memory folder, inc = an incoming folder, b = a backups folder.

_mf() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; }
_mem_setup() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; inc="$FX/inc"; b="$r/.claude/memkit-backups/t"; mkdir -p "$inc"; }

test_init_is_idempotent() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; echo extra >> "$m/MEMORY.md"; mk_init_memory "$r"
                         assert_contains "$(cat "$m/MEMORY.md")" extra; assert_file "$m/working-rules/INDEX.md"; assert_file "$m/unsorted/INDEX.md"; assert_file "$m/.memkit-id"
                         assert_file "$m/archive"; assert_contains "$(cat "$m/MEMORY.md")" "<!-- memkit:areas -->"
                         assert_eq "$(mk_project_id "$r")" "$(cat "$m/.memkit-id")"
                         assert_contains "$(cat "$m/working-rules/INDEX.md")" "## Always for this area"; }
test_init_keeps_existing_files() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; _mf "$m/working-rules/INDEX.md" "mine"; _mf "$m/MEMORY.md" "my own"
                         mk_init_memory "$r"; assert_eq "mine" "$(cat "$m/working-rules/INDEX.md")"; assert_eq "my own" "$(cat "$m/MEMORY.md")"; }
test_init_needs_existing_root() { fx_new; assert_exit 2 mk_init_memory "$FX/nope"; assert_exit 2 mk_init_memory; }
test_init_relative_root() { fx_new; r=$(fx_project p); ( cd "$r" && mk_init_memory . ); assert_file "$r/.claude/memory/.memkit-id"; }
test_add_area()        { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" shaders "shader code"; mk_add_area "$m" shaders "shader code"
                         assert_eq 1 "$(grep -c '^- \[shaders\](shaders/INDEX.md) — shader code$' "$m/MEMORY.md")"; assert_file "$m/shaders/INDEX.md"
                         assert_eq "# shaders" "$(head -n 1 "$m/shaders/INDEX.md")"; assert_contains "$(cat "$m/shaders/INDEX.md")" "## Always for this area"; }
test_add_area_lands_after_marker() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" shaders "shader code"
                         line=$(grep -n -F '<!-- memkit:areas -->' "$m/MEMORY.md" | cut -d: -f1); at=$(grep -n -F '(shaders/INDEX.md)' "$m/MEMORY.md" | cut -d: -f1)
                         [ "$at" -gt "$line" ] || fail "area line not after the marker"
                         assert_eq 1 "$(grep -c -F '(working-rules/INDEX.md)' "$m/MEMORY.md")"; }
test_add_area_refuses_bad_names() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"
                         assert_exit 2 mk_add_area "$m" "" d; assert_exit 2 mk_add_area "$m" "a/b" d; assert_exit 2 mk_add_area "$m" ".hid" d
                         assert_exit 2 mk_add_area "$m" onlytwo; assert_exit 2 mk_add_area; }
test_add_area_needs_marker() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; assert_exit 2 mk_add_area "$m" x d
                         _mf "$m/MEMORY.md" "no marker here"; assert_exit 2 mk_add_area "$m" x d; assert_no_file "$m/x"; }
test_memory_find()     { fx_new; r=$(fx_project p); m="$r/.claude/memory"; fx_memory "$r" promo a; fx_memory "$r" archive a; fx_memory "$r" wiz b
                         assert_eq "archive/a.md
promo/a.md" "$(mk_memory_find "$m" a.md)"; assert_eq "wiz/b.md" "$(mk_memory_find "$m" b.md)"; assert_eq "" "$(mk_memory_find "$m" c.md)"
                         assert_exit 2 mk_memory_find "$m"; }

test_merge_into_nothing() { _mem_setup; _mf "$inc/promo/recon.md" r; _mf "$inc/promo/INDEX.md" i; _mf "$inc/MEMORY.md" M; _mf "$inc/map.md" p; _mf "$inc/.memkit-id" X
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_added=1"; assert_contains "$out" "memory_same=0"
                         assert_file "$m/promo/recon.md"; assert_file "$m/promo/INDEX.md"; assert_file "$m/MEMORY.md"; assert_file "$m/map.md"; assert_eq X "$(cat "$m/.memkit-id")"
                         assert_no_file "$b"; }
test_merge_new_file_copied() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$inc/promo/b.md" B
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_added=1"
                         assert_eq B "$(cat "$m/promo/b.md")"; assert_eq A "$(cat "$b/memory/promo/a.md")"; assert_no_file "$b/memory/memory"; }
test_merge_new_file_new_area() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$inc/fresh/b.md" B
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null; assert_eq B "$(cat "$m/fresh/b.md")"; }
test_merge_same_skipped() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$inc/promo/a.md" A
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_same=1"; assert_contains "$out" "memory_added=0"; assert_contains "$out" "memory_incoming=0"; }
test_merge_differs_set_aside() { _mem_setup; _mf "$m/promo/a.md" LOCAL; _mf "$inc/promo/a.md" INCOMING
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_incoming=1"
                         assert_eq LOCAL "$(cat "$m/promo/a.md")"; assert_eq INCOMING "$(cat "$m/promo/a.incoming.md")"; assert_eq LOCAL "$(cat "$b/memory/promo/a.md")"; }
test_merge_archived_stays_archived() { _mem_setup; _mf "$m/archive/a.md" A; _mf "$inc/promo/a.md" A
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_same=1"; assert_no_file "$m/promo/a.md"; }
test_merge_moved_area_stays() { _mem_setup; _mf "$m/wiz/a.md" LOCAL; _mf "$inc/promo/a.md" INCOMING
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null; assert_file "$m/wiz/a.incoming.md"; assert_no_file "$m/promo/a.md"; assert_eq LOCAL "$(cat "$m/wiz/a.md")"; }
test_merge_ambiguous_name() { _mem_setup; _mf "$m/promo/a.md" P; _mf "$m/wiz/a.md" W; _mf "$inc/promo/a.md" I
                         out=$(mk_memory_merge "$inc" "$m" "$b" 2>"$FX/err"); err=$(cat "$FX/err"); assert_contains "$out" "memory_ambiguous=1"
                         assert_contains "$err" "ambiguous	a.md	"; assert_contains "$err" "promo/a.md"; assert_contains "$err" "wiz/a.md"
                         assert_eq P "$(cat "$m/promo/a.md")"; assert_eq W "$(cat "$m/wiz/a.md")"; assert_eq I "$(cat "$m/promo/a.incoming.md")"; }
test_merge_index_differs() { _mem_setup; _mf "$m/promo/INDEX.md" LOCAL; _mf "$inc/promo/INDEX.md" INCOMING; _mf "$m/MEMORY.md" M; _mf "$inc/MEMORY.md" N
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_file "$m/promo/INDEX.incoming.md"; assert_eq LOCAL "$(cat "$m/promo/INDEX.md")"
                         assert_eq N "$(cat "$m/MEMORY.incoming.md")"; assert_contains "$out" "memory_incoming=0"; assert_contains "$out" "memory_added=0"; }
test_merge_keeps_local_id() { _mem_setup; _mf "$m/.memkit-id" L; _mf "$inc/.memkit-id" I
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null; assert_eq L "$(cat "$m/.memkit-id")"; assert_no_file "$m/.memkit-id.incoming.md"; assert_no_file "$m/.memkit-id.incoming"; }
test_merge_structural_missing_copied() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$inc/map.md" P; _mf "$inc/promo/INDEX.md" I
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_eq P "$(cat "$m/map.md")"; assert_eq I "$(cat "$m/promo/INDEX.md")"; assert_contains "$out" "memory_added=0"; }
test_merge_ignores_incoming_files() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$inc/promo/a.md" A; _mf "$inc/promo/z.incoming.md" Z
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_no_file "$m/promo/z.incoming.md"; assert_contains "$out" "memory_added=0"; assert_contains "$out" "memory_same=1"; }
test_merge_into_nothing_counts_memories_only() { _mem_setup; _mf "$inc/promo/a.md" A; _mf "$inc/promo/b.md" B; _mf "$inc/promo/c.incoming.md" C; _mf "$inc/MEMORY.md" M
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_added=2"; assert_no_file "$m/promo/c.incoming.md"; }
test_merge_incoming_file_existing() { _mem_setup; _mf "$m/promo/a.md" LOCAL; _mf "$m/promo/a.incoming.md" OLD; _mf "$inc/promo/a.md" NEW
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null; assert_eq NEW "$(cat "$m/promo/a.incoming.md")"; assert_eq OLD "$(cat "$b/memory/promo/a.incoming.md")"
                         assert_eq LOCAL "$(cat "$m/promo/a.md")"; }
test_merge_twice_changes_nothing() { _mem_setup; _mf "$m/promo/a.md" LOCAL; _mf "$m/wiz/c.md" C1; _mf "$m/promo/c.md" C2
                         _mf "$inc/promo/a.md" INCOMING; _mf "$inc/promo/new.md" N; _mf "$inc/promo/c.md" C3; _mf "$inc/promo/INDEX.md" I
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null 2>&1; before=$(cd "$m" && find . -type f | sort | xargs cat | cksum); files=$(cd "$m" && find . -type f | sort)
                         out=$(mk_memory_merge "$inc" "$m" "$FX/b2" 2>/dev/null); assert_contains "$out" "memory_added=0"
                         assert_eq "$files" "$(cd "$m" && find . -type f | sort)"; assert_eq "$before" "$(cd "$m" && find . -type f | sort | xargs cat | cksum)"; }
test_merge_usage()     { fx_new; assert_exit 2 mk_memory_merge; assert_exit 2 mk_memory_merge a b; assert_exit 2 mk_memory_merge "$FX/nope" "$FX/m" "$FX/b"; }

test_review_order()    { _mem_setup; mkdir -p "$m"
                         _mf "$m/promo/a.md" $'---\nname: a\n---\n**Review by:** 2026-01-01'
                         _mf "$m/promo/b.md" $'---\nname: b\nmetadata:\n  type: project\n  modified: 2026-03-01\n---\n**Review by:** 2099-01-01'
                         _mf "$m/promo/c.md" $'---\nname: c\nmetadata:\n  modified: 2026-02-01\n---\nbody'
                         _mf "$m/archive/z.md" $'---\nname: z\n---\n**Review by:** 2020-01-01'
                         _mf "$m/promo/INDEX.md" index; _mf "$m/MEMORY.md" M; _mf "$m/map.md" P; _mf "$m/promo/q.incoming.md" $'**Review by:** 2020-01-01'
                         out=$(mk_review_list "$m" 2026-12-26 | cut -f1,4 | tr '\t' ' ' | tr '\n' ';')
                         assert_eq "overdue promo/a.md;undated promo/c.md;dated promo/b.md;" "$out"
                         assert_eq "overdue	2026-01-01		promo/a.md" "$(mk_review_list "$m" 2026-12-26 | head -n 1)"
                         assert_eq "dated	2099-01-01	2026-03-01	promo/b.md" "$(mk_review_list "$m" 2026-12-26 | tail -n 1)"; }
test_review_sorting_rules() { _mem_setup; mkdir -p "$m"
                         _mf "$m/x/late.md" $'---\nname: l\n---\n**Review by:** 2026-06-01'; _mf "$m/x/early.md" $'---\nname: e\n---\n**Review by:** 2026-02-01'
                         _mf "$m/x/old.md" $'---\nname: o\nmetadata:\n  modified: 2025-01-01\n---\nb'; _mf "$m/x/none.md" $'---\nname: n\n---\nb'
                         out=$(mk_review_list "$m" 2026-12-26 | cut -f4 | tr '\n' ';')
                         assert_eq "x/early.md;x/late.md;x/none.md;x/old.md;" "$out"; }
test_review_today_boundary() { _mem_setup; mkdir -p "$m"; _mf "$m/x/t.md" $'---\nname: t\n---\n**Review by:** 2026-12-26'
                         assert_eq "dated" "$(mk_review_list "$m" 2026-12-26 | cut -f1)"; assert_eq "overdue" "$(mk_review_list "$m" 2026-12-27 | cut -f1)"; }
test_review_default_today() { _mem_setup; mkdir -p "$m"; _mf "$m/x/t.md" $'---\nname: t\n---\n**Review by:** 2000-01-01'; assert_eq "overdue" "$(mk_review_list "$m" | cut -f1)"; }
test_review_usage()    { fx_new; assert_exit 2 mk_review_list; assert_exit 2 mk_review_list "$FX/nope"; }

test_drift_clean()     { fx_new; r=$(fx_project p); m="$r/.claude/memory"; fx_memory "$r" promo a; assert_eq "" "$(mk_check_drift "$m")"
                         mk_init_memory "$r"; assert_eq "" "$(mk_check_drift "$m")"; }
test_drift_finds_all() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; fx_memory "$r" promo a
                         echo "- [x](promo/a.md) — x" >> "$m/MEMORY.md"
                         _mf "$m/promo/orphan.md" body; echo "- [gone](gone.md)" >> "$m/promo/INDEX.md"
                         fx_memory "$r" unsorted u; _mf "$m/promo/a.incoming.md" inc
                         out=$(mk_check_drift "$m")
                         assert_contains "$out" "stray-top-line	promo/a.md	- [x](promo/a.md) — x"; assert_contains "$out" "no-index-line	promo/orphan.md"
                         assert_contains "$out" "dead-index-line	promo/INDEX.md	gone.md"; assert_contains "$out" "unsorted	unsorted/u.md"
                         assert_contains "$out" "incoming	promo/a.incoming.md"
                         assert_eq 5 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"; }
test_drift_ignores_archive() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; _mf "$m/archive/old.md" body; assert_eq "" "$(mk_check_drift "$m")"; }
test_drift_usage()     { fx_new; assert_exit 2 mk_check_drift; assert_exit 2 mk_check_drift "$FX/nope"; }

test_merge_never_replaces_name_differing_in_case() { _mem_setup; _mf "$m/promo/Recon.md" LOCAL; _mf "$inc/promo/recon.md" INCOMING
                         out=$(mk_memory_merge "$inc" "$m" "$b") || fail "merge failed"; assert_contains "$out" "memory_added="
                         assert_eq LOCAL "$(cat "$m/promo/Recon.md")"; assert_eq LOCAL "$(cat "$b/memory/promo/Recon.md")"
                         case "$out" in *"memory_added=1"*) assert_eq INCOMING "$(cat "$m/promo/recon.md")" ;;
                                        *) assert_eq INCOMING "$(cat "$m/promo/recon.incoming.md")" ;; esac; }
test_merge_never_replaces_index_differing_in_case() { _mem_setup; _mf "$m/promo/INDEX.md" LOCAL; _mf "$inc/promo/Index.md" INCOMING
                         mk_memory_merge "$inc" "$m" "$b" >/dev/null || fail "merge failed"; assert_eq LOCAL "$(cat "$m/promo/INDEX.md")"; }
test_merge_through_symlinked_memory_folder() { _mem_setup; mkdir -p "$r/.claude"; _mf "$FX/real/promo/a.md" LOCAL; ln -s "$FX/real" "$m"; _mf "$inc/promo/a.md" INCOMING
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_incoming=1"; assert_contains "$out" "memory_added=0"
                         assert_eq LOCAL "$(cat "$FX/real/promo/a.md")"; assert_eq INCOMING "$(cat "$FX/real/promo/a.incoming.md")"; assert_eq LOCAL "$(cat "$b/memory/promo/a.md")"; }
test_review_and_drift_through_symlink() { _mem_setup; mkdir -p "$r/.claude"; _mf "$FX/real/promo/a.md" $'---\nname: a\n---\n**Review by:** 2026-01-01'; _mf "$FX/real/promo/INDEX.md" "- [a](a.md)"
                         _mf "$FX/real/promo/o.md" body; _mf "$FX/real/promo/a.incoming.md" x; ln -s "$FX/real" "$m"
                         assert_eq "$(mk_review_list "$FX/real" 2026-12-26)" "$(mk_review_list "$m" 2026-12-26)"; assert_contains "$(mk_review_list "$m" 2026-12-26)" "promo/a.md"
                         assert_eq "$(mk_check_drift "$FX/real")" "$(mk_check_drift "$m")"; assert_contains "$(mk_check_drift "$m")" "no-index-line	promo/o.md"; }
test_merge_area_map_md_is_a_memory() { _mem_setup; _mf "$m/map.md" ROOTMAP; _mf "$inc/promo/map.md" AREAMAP
                         out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_added=1"; assert_eq AREAMAP "$(cat "$m/promo/map.md")"
                         assert_eq ROOTMAP "$(cat "$m/map.md")"; assert_no_file "$m/map.incoming.md"; }
test_merge_into_nothing_copies_whole_folder() { _mem_setup; _mf "$inc/promo/a.md" P; _mf "$inc/wiz/a.md" W
                         out=$(mk_memory_merge "$inc" "$m" "$b" 2>"$FX/err"); assert_contains "$out" "memory_added=2"; assert_contains "$out" "memory_incoming=0"; assert_contains "$out" "memory_ambiguous=0"
                         assert_eq P "$(cat "$m/promo/a.md")"; assert_eq W "$(cat "$m/wiz/a.md")"; assert_eq "" "$(cat "$FX/err")"; }

# Area INDEX.md layout, and drift with that layout.
_index_want() { printf '# %s\n\n## Always for this area\n\n## Memories\n\n' "$1" > "$FX/want.$1"; cmp -s -- "$FX/want.$1" "$2" || fail "INDEX.md layout differs: $2"; }
test_index_layout_init_and_add_area() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" shaders "shader code"
                         _index_want working-rules "$m/working-rules/INDEX.md"; _index_want unsorted "$m/unsorted/INDEX.md"; _index_want shaders "$m/shaders/INDEX.md"; }
test_drift_clean_with_index_headings() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" shaders "shader code"
                         _mf "$m/shaders/glow.md" $'---\nname: glow\n---\nbody'; echo "- [glow](glow.md) — how glow builds" >> "$m/shaders/INDEX.md"
                         _mf "$m/working-rules/style.md" body; echo "- [style](style.md) — style" >> "$m/working-rules/INDEX.md"
                         assert_eq "" "$(mk_check_drift "$m")"
                         _mf "$m/shaders/lost.md" body; assert_eq "no-index-line	shaders/lost.md" "$(mk_check_drift "$m")"; }

# resolve-incoming: a set-aside copy is moved into the backups folder, never deleted.
test_resolve_incoming_relative() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; _mf "$m/promo/a.incoming.md" INC
                         out=$(mk_resolve_incoming "$r" .claude/memory/promo/a.incoming.md) || fail "resolve failed"
                         assert_no_file "$m/promo/a.incoming.md"; dest="${out#moved	}"
                         assert_eq "moved	$dest" "$out"; assert_eq INC "$(cat "$dest")"
                         case "$dest" in "$r/.claude/memkit-backups/"[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]"/resolved/.claude/memory/promo/a.incoming.md") ;;
                           *) fail "unexpected destination: $dest" ;; esac; }
test_resolve_incoming_absolute_and_plain_incoming() { fx_new; r=$(fx_project "my p"); _mf "$r/CLAUDE.md.incoming" C
                         out=$(mk_resolve_incoming "$r" "$r/CLAUDE.md.incoming") || fail "resolve failed"
                         assert_no_file "$r/CLAUDE.md.incoming"; assert_contains "$out" "/resolved/CLAUDE.md.incoming"; assert_eq C "$(cat "${out#moved	}")"; }
test_resolve_incoming_never_overwrites() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; export MEMKIT_STAMP=20261226-101500
                         clash="$r/.claude/memkit-backups/$MEMKIT_STAMP/resolved/.claude/memory/promo/a.incoming.md"
                         _mf "$clash" OLD; _mf "$m/promo/a.incoming.md" NEW
                         out=$(mk_resolve_incoming "$r" .claude/memory/promo/a.incoming.md) || fail "resolve failed"
                         assert_eq OLD "$(cat "$clash")"; assert_eq "moved	$clash.1" "$out"; assert_eq NEW "$(cat "$clash.1")"; }
test_resolve_incoming_refuses() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; _mf "$m/promo/a.md" A; _mf "$FX/out.incoming.md" O; _mf "$m/promo/b.incoming.md" B
                         assert_exit 2 mk_resolve_incoming "$r" .claude/memory/promo/a.md; assert_file "$m/promo/a.md"
                         assert_exit 2 mk_resolve_incoming "$r" "$FX/out.incoming.md"; assert_file "$FX/out.incoming.md"
                         assert_exit 2 mk_resolve_incoming "$r" "../out.incoming.md"; assert_exit 2 mk_resolve_incoming "$r" "$r/../out.incoming.md"
                         assert_exit 2 mk_resolve_incoming "$r" .claude/memory/promo/none.incoming.md
                         assert_exit 2 mk_resolve_incoming "$FX/nope" x.incoming.md; assert_exit 2 mk_resolve_incoming "$r"
                         assert_file "$m/promo/b.incoming.md"; assert_file "$FX/out.incoming.md"; assert_no_file "$r/.claude/memkit-backups"; }

# backup: an exact copy into the backups folder before a file is changed; the source stays.
test_backup_copy_identical() { fx_new; r=$(fx_project p); printf 'line one\nline two\n' > "$r/CLAUDE.md"; touch -t 202001020304 "$r/CLAUDE.md"; cp -p "$r/CLAUDE.md" "$FX/orig"
                         out=$(mk_backup "$r" CLAUDE.md) || fail "backup failed"; dest="${out#backup	}"
                         assert_eq "backup	$dest" "$out"
                         case "$dest" in "$r/.claude/memkit-backups/"[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]"/CLAUDE.md") ;;
                           *) fail "unexpected destination: $dest" ;; esac
                         cmp -s -- "$FX/orig" "$dest" || fail "copy differs"; cmp -s -- "$FX/orig" "$r/CLAUDE.md" || fail "source changed"
                         { [ "$dest" -nt "$r/CLAUDE.md" ] || [ "$r/CLAUDE.md" -nt "$dest" ]; } && fail "file time not kept"; return 0; }
test_backup_path_with_spaces() { fx_new; r=$(fx_project "my p" "re po"); _mf "$r/re po/.claude/settings.local.json" '{ "a": 1 }'
                         out=$(mk_backup "$r" "$r/re po/.claude/settings.local.json") || fail "backup failed"; dest="${out#backup	}"
                         case "$dest" in "$r/.claude/memkit-backups/"*"/re po/.claude/settings.local.json") ;; *) fail "unexpected destination: $dest" ;; esac
                         assert_eq '{ "a": 1 }' "$(cat "$dest")"; assert_file "$r/re po/.claude/settings.local.json"; }
test_backup_same_second_never_overwrites() { fx_new; r=$(fx_project p); export MEMKIT_STAMP=20261226-101500; d="$r/.claude/memkit-backups/$MEMKIT_STAMP"
                         _mf "$r/CLAUDE.md" OLD; o1=$(mk_backup "$r" CLAUDE.md); _mf "$r/CLAUDE.md" NEW; o2=$(mk_backup "$r" CLAUDE.md); _mf "$r/CLAUDE.md" THIRD; o3=$(mk_backup "$r" CLAUDE.md)
                         assert_eq "backup	$d/CLAUDE.md" "$o1"; assert_eq "backup	$d/CLAUDE.md.1" "$o2"; assert_eq "backup	$d/CLAUDE.md.2" "$o3"
                         assert_eq OLD "$(cat "$d/CLAUDE.md")"; assert_eq NEW "$(cat "$d/CLAUDE.md.1")"; assert_eq THIRD "$(cat "$d/CLAUDE.md.2")"; }
test_backup_stamp_seam_ignores_bad_values() { fx_new; r=$(fx_project p); _mf "$r/CLAUDE.md" C
                         out=$(MEMKIT_STAMP="../x" mk_backup "$r" CLAUDE.md) || fail "backup failed"
                         case "${out#backup	}" in "$r/.claude/memkit-backups/"[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]"/CLAUDE.md") ;; *) fail "unexpected destination: $out" ;; esac; }
test_backup_refuses() { fx_new; r=$(fx_project p); _mf "$FX/out.md" O; _mf "$r/real.md" R; ln -s "$r/real.md" "$r/link.md"; mkdir -p "$r/dir"
                         assert_exit 2 mk_backup "$r" "$FX/out.md"; assert_exit 2 mk_backup "$r" ../out.md; assert_exit 2 mk_backup "$r" "$r/../out.md"
                         assert_exit 2 mk_backup "$r" sub/../real.md; assert_exit 2 mk_backup "$r" none.md; assert_exit 2 mk_backup "$r" link.md
                         assert_exit 2 mk_backup "$r" dir; assert_exit 2 mk_backup "$FX/nope" real.md; assert_exit 2 mk_backup "$r"
                         assert_no_file "$r/.claude/memkit-backups"; assert_file "$r/real.md"; assert_file "$r/link.md"; }
test_backup_cli() { fx_new; r=$(fx_project p); _mf "$r/CLAUDE.md" C
                         out=$(bash "$ROOT/scripts/memkit.sh" backup "$r" CLAUDE.md) || fail "cli backup failed"; assert_eq C "$(cat "${out#backup	}")"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" backup "$r"; }

# A second set-aside copy is named <name>.2.incoming.md: still a set-aside copy everywhere.
test_numbered_incoming_is_a_set_aside_copy() { _mem_setup; _mf "$m/promo/x.md" $'---\nname: x\n---\nbody'; _mf "$m/promo/INDEX.md" "- [x](x.md)"
                         _mf "$m/promo/x.2.incoming.md" $'---\nname: x\n---\n**Review by:** 2000-01-01'
                         assert_eq "undated		promo/x.md" "$(mk_review_list "$m" 2026-12-26 | cut -f1,2,4)"
                         _mf "$inc/promo/y.2.incoming.md" Y; out=$(mk_memory_merge "$inc" "$m" "$b"); assert_contains "$out" "memory_added=0"; assert_no_file "$m/promo/y.2.incoming.md"
                         out=$(mk_resolve_incoming "$r" .claude/memory/promo/x.2.incoming.md) || fail "resolve refused x.2.incoming.md"
                         assert_no_file "$m/promo/x.2.incoming.md"; assert_contains "$out" "/resolved/.claude/memory/promo/x.2.incoming.md"; }

# move-memory: moves one memory into an area (archive/ included); never overwrites, touches no index.
_mv_setup() { _mem_setup; _mf "$m/promo/a.md" A; _mf "$m/promo/INDEX.md" "- [a](a.md)"; _mf "$m/wiz/INDEX.md" "# wiz"; _mf "$m/MEMORY.md" M; }
_mv_snap() { ( cd "$1" && find . | LC_ALL=C sort && find . -type f | LC_ALL=C sort | while IFS= read -r f; do cat -- "$f"; done ) | cksum; }
test_move_memory_into_area() { _mv_setup
                         out=$(mk_memory_move "$m" promo/a.md wiz) || fail "move failed"; assert_eq "moved	wiz/a.md" "$out"
                         assert_no_file "$m/promo/a.md"; assert_eq A "$(cat "$m/wiz/a.md")"
                         assert_eq "- [a](a.md)" "$(cat "$m/promo/INDEX.md")"; assert_eq "# wiz" "$(cat "$m/wiz/INDEX.md")"; assert_eq M "$(cat "$m/MEMORY.md")"; }
test_move_memory_makes_archive() { _mv_setup; assert_no_file "$m/archive"
                         out=$(mk_memory_move "$m" promo/a.md archive) || fail "move failed"; assert_eq "moved	archive/a.md" "$out"
                         assert_eq A "$(cat "$m/archive/a.md")"; assert_no_file "$m/promo/a.md"; assert_no_file "$m/archive/INDEX.md"; }
test_move_memory_from_top_and_unsorted() { _mv_setup; _mf "$m/unsorted/u.md" U; _mf "$m/top.md" T
                         assert_eq "moved	wiz/u.md" "$(mk_memory_move "$m" unsorted/u.md wiz)"; assert_eq "moved	wiz/top.md" "$(mk_memory_move "$m" ./top.md wiz)"
                         assert_eq U "$(cat "$m/wiz/u.md")"; assert_eq T "$(cat "$m/wiz/top.md")"; assert_no_file "$m/unsorted/u.md"; assert_no_file "$m/top.md"; }
test_move_memory_spaces() { _mem_setup; _mf "$m/my area/my note.md" N
                         out=$(mk_memory_move "$m" "my area/my note.md" "other area") || fail "move failed"; assert_eq "moved	other area/my note.md" "$out"
                         assert_eq N "$(cat "$m/other area/my note.md")"; assert_no_file "$m/my area/my note.md"; }
test_move_memory_target_exists() { _mv_setup; _mf "$m/wiz/a.md" OTHER
                         assert_exit 1 mk_memory_move "$m" promo/a.md wiz; assert_eq A "$(cat "$m/promo/a.md")"; assert_eq OTHER "$(cat "$m/wiz/a.md")"
                         ln -s "$FX/nowhere" "$m/wiz/b.md"; _mf "$m/promo/b.md" B; assert_exit 1 mk_memory_move "$m" promo/b.md wiz; assert_eq B "$(cat "$m/promo/b.md")"; }
test_move_memory_target_exists_other_case() { _mv_setup; _mf "$m/wiz/A.md" UPPER
                         if [ -e "$m/wiz/a.md" ]; then
                           assert_exit 1 mk_memory_move "$m" promo/a.md wiz; assert_eq A "$(cat "$m/promo/a.md")"
                         else
                           mk_memory_move "$m" promo/a.md wiz >/dev/null || fail "move failed on a case-sensitive file system"; assert_eq A "$(cat "$m/wiz/a.md")"
                         fi
                         assert_eq UPPER "$(cat "$m/wiz/A.md")"; }
test_move_memory_refusals_move_nothing() { _mv_setup; _mf "$m/map.md" P; _mf "$m/.memkit-id" X; _mf "$m/promo/a.incoming.md" I; _mf "$m/promo/a.2.incoming.md" J
                         mkdir -p "$m/promo/dir.md"; ln -s "$m/promo/a.md" "$m/promo/link.md"; _mf "$FX/outside.md" O
                         before=$(_mv_snap "$m")
                         assert_exit 2 mk_memory_move "$m" promo/none.md wiz; assert_exit 2 mk_memory_move "$m" promo/dir.md wiz; assert_exit 2 mk_memory_move "$m" promo/link.md wiz
                         assert_exit 2 mk_memory_move "$m" ../outside.md wiz; assert_exit 2 mk_memory_move "$m" promo/../promo/a.md wiz
                         assert_exit 2 mk_memory_move "$m" MEMORY.md wiz; assert_exit 2 mk_memory_move "$m" map.md wiz; assert_exit 2 mk_memory_move "$m" promo/INDEX.md wiz
                         assert_exit 2 mk_memory_move "$m" .memkit-id wiz; assert_exit 2 mk_memory_move "$m" promo/a.incoming.md wiz; assert_exit 2 mk_memory_move "$m" promo/a.2.incoming.md wiz
                         assert_exit 2 mk_memory_move "$m" promo/a.md ""; assert_exit 2 mk_memory_move "$m" promo/a.md wiz/sub; assert_exit 2 mk_memory_move "$m" promo/a.md ..
                         assert_exit 2 mk_memory_move "$m" promo/a.md .hid; assert_exit 2 mk_memory_move "$m" promo/a.md promo
                         assert_exit 2 mk_memory_move "$m" promo/a.md; assert_exit 2 mk_memory_move; assert_exit 2 mk_memory_move "$FX/nope" promo/a.md wiz
                         assert_eq "$before" "$(_mv_snap "$m")"; assert_file "$FX/outside.md"; assert_no_file "$m/.hid"; assert_no_file "$m/wiz/sub"; }
test_move_memory_through_symlink() { _mem_setup; mkdir -p "$r/.claude"; _mf "$FX/real/promo/a.md" A; ln -s "$FX/real" "$m"
                         out=$(mk_memory_move "$m" promo/a.md archive) || fail "move failed"; assert_eq "moved	archive/a.md" "$out"
                         assert_eq A "$(cat "$FX/real/archive/a.md")"; assert_no_file "$FX/real/promo/a.md"; [ -L "$m" ] || fail "memory folder link replaced"; }
test_move_memory_cli() { _mv_setup
                         out=$(bash "$ROOT/scripts/memkit.sh" move-memory "$m" promo/a.md archive) || fail "cli move failed"; assert_eq "moved	archive/a.md" "$out"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" move-memory "$m" archive/a.md archive; assert_file "$m/archive/a.md"; }

# review-list with reviewed dates from the per-device record (<root>/.claude/memkit.local).
_rv_setup() { _mem_setup; mkdir -p "$m"
              _mf "$m/x/a.md" $'---\nname: a\nmodified: 2026-01-01\n---\nbody'; _mf "$m/x/b.md" $'---\nname: b\nmodified: 2026-02-01\n---\nbody'; }
_rv_order() { mk_review_list "$m" 2026-12-26 | cut -f4 | tr '\n' ';'; }
test_review_marked_goes_behind() { _rv_setup; assert_eq "x/a.md;x/b.md;" "$(_rv_order)"
                         mk_mark_reviewed "$r" a.md today=2026-12-01; assert_eq "x/b.md;x/a.md;" "$(_rv_order)"
                         assert_eq "undated		2026-01-01	x/a.md" "$(mk_review_list "$m" 2026-12-26 | tail -n 1)"; }
test_review_modified_after_reviewed() { _rv_setup; _mf "$m/x/a.md" $'---\nname: a\nmodified: 2026-06-01\n---\nbody'; _mf "$m/x/b.md" $'---\nname: b\nmodified: 2026-04-01\n---\nbody'
                         mk_mark_reviewed "$r" a.md today=2026-03-01; assert_eq "x/b.md;x/a.md;" "$(_rv_order)"
                         mk_mark_reviewed "$r" b.md today=2026-05-01; assert_eq "x/b.md;x/a.md;" "$(_rv_order)"
                         mk_mark_reviewed "$r" b.md today=2026-07-01; assert_eq "x/a.md;x/b.md;" "$(_rv_order)"; }
test_review_timestamp_modified() { _rv_setup; _mf "$m/x/a.md" $'---\nname: a\nmodified: "2026-03-01T10:00:00.000Z"\n---\nbody'
                         mk_mark_reviewed "$r" b.md today=2026-03-05; assert_eq "x/a.md;x/b.md;" "$(_rv_order)"
                         mk_mark_reviewed "$r" b.md today=2026-02-20; assert_eq "x/b.md;x/a.md;" "$(_rv_order)"; }
test_review_overdue_first_even_if_marked() { _rv_setup; _mf "$m/x/o.md" $'---\nname: o\nmodified: 2026-12-20\n---\n**Review by:** 2026-01-01'
                         mk_mark_reviewed "$r" o.md today=2026-12-26
                         assert_eq "overdue	2026-01-01	2026-12-20	x/o.md" "$(mk_review_list "$m" 2026-12-26 | head -n 1)"; }
test_review_marked_twice_one_date() { _rv_setup; mk_mark_reviewed "$r" a.md today=2026-01-15; mk_mark_reviewed "$r" a.md today=2026-03-01
                         assert_eq 1 "$(mk_record_list "$r" reviewed | wc -l | tr -d ' ')"; assert_eq "x/b.md;x/a.md;" "$(_rv_order)"; }
test_review_no_record_unchanged() { _rv_setup; _mf "$m/x/c.md" $'---\nname: c\n---\nbody'; _mf "$m/x/d.md" $'---\nname: d\n---\n**Review by:** 2099-01-01'
                         before=$(mk_review_list "$m" 2026-12-26); assert_no_file "$r/.claude/memkit.local"
                         mk_record_add "$r" chats . X; assert_eq "$before" "$(mk_review_list "$m" 2026-12-26)"
                         assert_eq "$before" "$(mk_review_list "$m/" 2026-12-26)"; assert_eq "$before" "$(mk_review_list "$m" today=2026-12-26)"
                         mkdir -p "$FX/other"; cp -R "$m/." "$FX/other/"; mk_mark_reviewed "$r" a.md today=2026-12-01
                         assert_eq "$before" "$(mk_review_list "$FX/other" 2026-12-26)"; }
test_review_marked_name_with_spaces() { _rv_setup; _mf "$m/x/my note.md" $'---\nname: n\nmodified: 2025-01-01\n---\nbody'
                         assert_eq "x/my note.md;x/a.md;x/b.md;" "$(_rv_order)"
                         mk_mark_reviewed "$r" "my note.md" today=2026-12-01; assert_eq "x/a.md;x/b.md;x/my note.md;" "$(_rv_order)"; }
test_review_mark_follows_a_move() { _rv_setup; mk_mark_reviewed "$r" a.md today=2026-12-01; mk_memory_move "$m" x/a.md y >/dev/null
                         assert_eq "x/b.md;y/a.md;" "$(_rv_order)"; }

# check-drift: in an INDEX.md with a "## Memories" heading only list lines under it are memory lines;
# MEMORY.md lines count as stray only when they link to a plain .md path inside the memory folder.
_dr_setup() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" promo "promo work"
              _mf "$m/promo/a.md" $'---\nname: a\n---\nbody'; echo "- [a](a.md) — a" >> "$m/promo/INDEX.md"; }
_dr_always() { awk -v rule="$2" '{ print } /^## Always for this area/ { print ""; print rule }' "$1" > "$1.t" && mv "$1.t" "$1"; }
test_drift_dead_link_in_always_section_ignored() { _dr_setup; _dr_always "$m/promo/INDEX.md" "- Follow [the guide](docs/guide.md)"
                         assert_eq "" "$(mk_check_drift "$m")"; }
test_drift_dead_link_in_memories_section_reported() { _dr_setup; echo "- [gone](gone.md) — gone" >> "$m/promo/INDEX.md"
                         echo "## Later" >> "$m/promo/INDEX.md"; echo "- [x](later.md)" >> "$m/promo/INDEX.md"
                         assert_eq "dead-index-line	promo/INDEX.md	gone.md" "$(mk_check_drift "$m")"; }
test_drift_index_without_headings_as_before() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; fx_memory "$r" promo a
                         echo "Follow [the guide](docs/guide.md)" >> "$m/promo/INDEX.md"; _mf "$m/promo/b.md" body; echo "note on [b](b.md)" >> "$m/promo/INDEX.md"
                         assert_eq "dead-index-line	promo/INDEX.md	docs/guide.md" "$(mk_check_drift "$m")"; }
test_drift_memory_linked_only_from_always_has_no_line() { _dr_setup; _mf "$m/promo/b.md" body; _dr_always "$m/promo/INDEX.md" "- Read [b](b.md) first"
                         assert_eq "no-index-line	promo/b.md" "$(mk_check_drift "$m")"; }
test_drift_stray_only_plain_memory_paths() { _dr_setup
                         for l in "- [x](../../docs/guide.md)" "- [x](#part)" "- [x](https://example.com/a.md)" "- [x](/abs/a.md)" "- [x](mailto:me@example.com)" \
                                  "- [x](promo/../a.md)" "- [x](notes.txt)" "Some text with [a link](a.md)"; do
                           printf '%s\n' "$l" >> "$m/MEMORY.md"; done
                         assert_eq "" "$(mk_check_drift "$m")"
                         printf '%s\n' "- [x](recon.md) — r" "- [y](promo/recon.md) — p" "- [z](promo/recon.md#part) — z" >> "$m/MEMORY.md"
                         assert_eq "stray-top-line	recon.md	- [x](recon.md) — r
stray-top-line	promo/recon.md	- [y](promo/recon.md) — p
stray-top-line	promo/recon.md	- [z](promo/recon.md#part) — z" "$(mk_check_drift "$m")"; }
test_drift_area_lines_not_stray() { _dr_setup; mk_add_area "$m" "big area" "spaces"; assert_contains "$(cat "$m/MEMORY.md")" "(promo/INDEX.md)"
                         assert_eq "" "$(mk_check_drift "$m")"; }

# Task 13 (F1): the home folder, or a folder above it, is never a project: init-memory refuses and writes nothing.
_snap() { ( cd "$1" && find . | LC_ALL=C sort ) | cksum; }
test_init_memory_refuses_home() { fx_new; ln -s "$HOME" "$FX/homelink"; before=$(_snap "$FX")
                         for d in "$HOME" "$HOME/" "$FX" "$FX/homelink"; do
                           out=$(mk_init_memory "$d" 2>"$FX/../err.$$"); rc=$?
                           assert_eq 2 "$rc"; assert_eq "" "$out"
                           assert_eq "The home folder cannot be a memkit project. Use the project's own folder." "$(cat "$FX/../err.$$")"
                         done
                         ( cd "$HOME" && mk_init_memory . ) >/dev/null 2>&1; assert_eq 2 "$?"
                         assert_exit 2 bash "$ROOT/scripts/memkit.sh" init-memory "$HOME"
                         rm -f "$FX/../err.$$"; assert_eq "$before" "$(_snap "$FX")"; }

# Task 13 (F3): MEMORY.md, map.md and INDEX.md saved with Windows line endings (CRLF) by an editor.
_crlf() { awk '{ printf "%s\r\n", $0 }' "$1" > "$1.t" && mv "$1.t" "$1"; }
test_add_area_on_crlf_memory_md() { fx_new; r=$(fx_project p); m="$r/.claude/memory"; mk_init_memory "$r"; mk_add_area "$m" one "first"; _crlf "$m/MEMORY.md"
                         mk_add_area "$m" shaders "shader code" || fail "add-area refused a CRLF MEMORY.md"
                         assert_eq 1 "$(grep -c "^- \[shaders\](shaders/INDEX.md) — shader code"$'\r'"\$" "$m/MEMORY.md")"
                         assert_eq 0 "$(grep -c -v $'\r$' "$m/MEMORY.md")"
                         line=$(grep -n -F '(one/INDEX.md)' "$m/MEMORY.md" | cut -d: -f1); at=$(grep -n -F '(shaders/INDEX.md)' "$m/MEMORY.md" | cut -d: -f1)
                         assert_eq $((line + 1)) "$at"
                         mk_add_area "$m" shaders "shader code"; assert_eq 1 "$(grep -c -F '(shaders/INDEX.md)' "$m/MEMORY.md")"; }
test_drift_on_crlf_files() { _dr_setup; _mf "$m/promo/b.md" body; echo "- [b](b.md) — b" >> "$m/promo/INDEX.md"; echo "- [gone](gone.md) — g" >> "$m/promo/INDEX.md"
                         echo "- [x](promo/a.md) — x" >> "$m/MEMORY.md"; _crlf "$m/promo/INDEX.md"; _crlf "$m/MEMORY.md"
                         assert_eq "stray-top-line	promo/a.md	- [x](promo/a.md) — x
dead-index-line	promo/INDEX.md	gone.md" "$(mk_check_drift "$m")"
                         _mf "$m/promo/c.md" body; assert_contains "$(mk_check_drift "$m")" "no-index-line	promo/c.md"
                         case "$(mk_check_drift "$m")" in *$'\r'*) fail "a carriage return in check-drift's output" ;; esac; }
test_review_list_on_crlf_memory() { _mem_setup; mkdir -p "$m"; _mf "$m/x/a.md" $'---\nname: a\nmodified: 2026-02-01\n---\n**Review by:** 2026-01-01'; _crlf "$m/x/a.md"
                         assert_eq "overdue	2026-01-01	2026-02-01	x/a.md" "$(mk_review_list "$m" 2026-12-26)"; }

# Task 13 (F10): an index line whose link has a #part or a "title" is a good line; a link with a scheme
# (mailto:, https:) or one that is not a relative .md path is never a dead line.
test_drift_link_with_fragment_or_title() { _dr_setup; _mf "$m/promo/b.md" body; _mf "$m/promo/c.md" body
                         echo "- [b](b.md#when) — b" >> "$m/promo/INDEX.md"; echo '- [c](c.md "the c note") — c' >> "$m/promo/INDEX.md"
                         assert_eq "" "$(mk_check_drift "$m")"
                         echo "- [gone](gone.md#x) — g" >> "$m/promo/INDEX.md"; echo '- [gone2](gone2.md "t") — g' >> "$m/promo/INDEX.md"
                         assert_eq "dead-index-line	promo/INDEX.md	gone.md
dead-index-line	promo/INDEX.md	gone2.md" "$(mk_check_drift "$m")"; }
test_drift_scheme_and_non_md_links_not_dead() { _dr_setup
                         for l in "- [mail](mailto:me@example.com)" "- [web](https://example.com/x.md)" "- [ftp](ftp://h/x.md)" "- [n](notes.txt)" \
                                  "- [d](docs/)" "- [s](#section)" "- [w](C:/x/y.md)"; do printf '%s\n' "$l" >> "$m/promo/INDEX.md"; done
                         assert_eq "" "$(mk_check_drift "$m")"
                         echo "- [g](../other/gone.md)" >> "$m/promo/INDEX.md"
                         assert_eq "dead-index-line	promo/INDEX.md	../other/gone.md" "$(mk_check_drift "$m")"; }

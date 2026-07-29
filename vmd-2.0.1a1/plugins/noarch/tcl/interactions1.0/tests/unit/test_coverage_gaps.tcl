################################################################################
# Coverage Gap Tests
# Fills specific untested code paths found during verification
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Coverage Gap Tests ===\n"

################################################################################
# A) Data Manager: get_pairs_at_frame edge cases
################################################################################

test gap_pairs_beyond_range {get_pairs_at_frame beyond analyzed range returns empty} -setup {
    reset_data
    ::Interactions::Data::store frame_pairs_hbonds [dict create 0 {k1} 1 {k2}]
    ::Interactions::Data::store frame_pairs_salt [dict create]
    ::Interactions::Data::store frame_pairs_contacts [dict create]
} -body {
    llength [::Interactions::Data::get_pairs_at_frame 999]
} -result 0

test gap_pairs_empty_storage {get_pairs_at_frame with completely empty storage} -setup {
    reset_data
    ::Interactions::Data::store frame_pairs_hbonds [dict create]
    ::Interactions::Data::store frame_pairs_salt [dict create]
    ::Interactions::Data::store frame_pairs_contacts [dict create]
} -body {
    llength [::Interactions::Data::get_pairs_at_frame 0]
} -result 0

################################################################################
# A) Data Manager: get_interaction_by_key with empty storage
################################################################################

test gap_interaction_by_key_empty {get_interaction_by_key with empty interactions} -setup {
    reset_data
    ::Interactions::Data::store interactions {}
} -body {
    ::Interactions::Data::get_interaction_by_key "A:10-B:20"
} -result {}

################################################################################
# A) Data Manager: get_num_frames when statistics missing frames_analyzed
################################################################################

test gap_num_frames_no_key {get_num_frames when statistics lacks frames_analyzed} -setup {
    reset_data
    ::Interactions::Data::store statistics [dict create total_interactions 5]
} -body {
    ::Interactions::Data::get_num_frames
} -result 0

################################################################################
# A) Data Manager: build_heatmap_matrix — persistence missing
################################################################################

test gap_heatmap_no_persistence {Heatmap uses 1 when persistence is missing} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain B resname LYS]]
    set interactions [list [dict create residA 10 chainA A resnameA SER residB 25 chainB B resnameB LYS]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 1

test gap_heatmap_accumulation {Heatmap accumulates multiple interactions in same cell} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain B resname LYS]]
    set interactions [list \
        [dict create residA 10 chainA A resnameA SER residB 25 chainB B resnameB LYS persistence 30.0] \
        [dict create residA 10 chainA A resnameA SER residB 25 chainB B resnameB LYS persistence 50.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 80.0

test gap_heatmap_reverse_lookup {Heatmap reverse lookup (interaction keys swapped)} -body {
    set res_a [list [dict create resid 25 chain B resname LYS]]
    set res_b [list [dict create resid 10 chain A resname SER]]
    # Interaction has chainA=A, residA=10 but residues have B in row, A in column
    set interactions [list [dict create residA 10 chainA A resnameA SER residB 25 chainB B resnameB LYS persistence 60.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 60.0

test gap_heatmap_interaction_not_in_residues {Interaction pair not in residue lists produces zeros} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain B resname LYS]]
    # Interaction has residue 99 which is not in res_a or res_b
    set interactions [list [dict create residA 99 chainA C resnameA PHE residB 88 chainB D resnameB TRP persistence 50.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 0

################################################################################
# A) Data Manager: store unknown key warning
################################################################################

test gap_store_unknown_type {Storing unknown type succeeds (with warning)} -setup {
    reset_data
} -body {
    # Should not error, just prints a warning
    ::Interactions::Data::store "unknown_type_xyz" "test_value"
    ::Interactions::Data::retrieve "unknown_type_xyz"
} -result "test_value"

################################################################################
# B) Analysis: detailed mode trajectory
################################################################################

test gap_detailed_mode_trajectory {Detailed mode tracks atom-level H-bonds across frames} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 3 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 1
    ::Interactions::Config::setval showTiming 0
    for {set f 0} {$f < 3} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        ::MockVMD::set_measure_contacts_for_frame $f {{} {}}
    }
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hbonds [dict get $results hbonds]
    # In detailed mode, keys include atom names
    set key [dict get [lindex $hbonds 0] key]
    # Key should contain atom names separated by |
    string match "*|*" $key
} -result 1

test gap_detailed_mode_persistence {Detailed mode persistence tracks correctly} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 4 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 1
    ::Interactions::Config::setval showTiming 0
    # H-bond in 3/4 frames
    for {set f 0} {$f < 3} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
    }
    ::MockVMD::set_measure_hbonds_for_frame 3 {{} {} {}}
    for {set f 0} {$f < 4} {incr f} {
        ::MockVMD::set_measure_contacts_for_frame $f {{} {}}
    }
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hbonds [dict get $results hbonds]
    dict get [lindex $hbonds 0] persistence
} -result "75.0"

################################################################################
# B) Analysis: progress callback that errors
################################################################################

test gap_progress_callback_error {Progress callback error propagates} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    for {set f 0} {$f < 2} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f {{} {} {}}
        ::MockVMD::set_measure_contacts_for_frame $f {{} {}}
    }
    proc bad_progress {cur tot} { error "progress error" }
} -body {
    # Callback error should propagate (no try/catch in analysis)
    catch {::Interactions::Analysis::analyze_trajectory 0 bad_progress} err
    string match "*progress error*" $err
} -cleanup {
    rename bad_progress ""
} -result 1

################################################################################
# B) Analysis: cache miss in salt bridge and contact detection
################################################################################

test gap_salt_cache_miss {Salt bridge skips atoms not in cache} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 0
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    # Use indices that won't be in the atom cache (999, 998)
    ::MockVMD::set_measure_hbonds_for_frame 0 {{} {} {}}
    ::MockVMD::set_measure_contacts_for_frame 0 [list {999} {998}]
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    # Salt bridges that reference uncached atoms should be skipped
    llength [dict get $results saltbridges]
} -result 0

################################################################################
# C) Config: frame range with numframes = 0
################################################################################

test gap_frame_range_zero_frames {Frame range with 0 frames returns 0 0} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 0
} -body {
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::get_frame_range 0
} -result {0 0}

test gap_frame_range_current_mode {Current mode returns current frame} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10 frame 3
} -body {
    ::Interactions::Config::setval analysisMode "current"
    ::Interactions::Config::get_frame_range 0
} -result {3 3}

test gap_frame_range_end_neg1 {Range mode with end=-1 uses last frame} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
} -body {
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 2
    ::Interactions::Config::setval frameEnd -1
    ::Interactions::Config::get_frame_range 0
} -result {2 9}

test gap_frame_range_invalid_mode {Invalid mode defaults to all frames} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 5
} -body {
    ::Interactions::Config::setval analysisMode "bogus"
    ::Interactions::Config::get_frame_range 0
} -result {0 4}

test gap_frame_range_start_clamped {Start > numframes clamped to last} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 5
} -body {
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 100
    ::Interactions::Config::setval frameEnd 200
    ::Interactions::Config::get_frame_range 0
} -result {4 4}

################################################################################
# C) Config: get_analysis_options completeness
################################################################################

test gap_analysis_options_all_keys {get_analysis_options has all expected keys} -setup {
    reset_config
} -body {
    set opts [::Interactions::Config::get_analysis_options]
    set keys {compute_hbonds compute_salt compute_contacts hbond_dist_cutoff hbond_angle_cutoff salt_dist_cutoff contact_dist_cutoff persistence_threshold}
    set all_present 1
    foreach k $keys {
        if {![dict exists $opts $k]} {
            set all_present 0
        }
    }
    set all_present
} -result 1

################################################################################
# D) CSV Export: missing persistence and contact_type fields
################################################################################

test gap_csv_missing_persistence {CSV export handles missing persistence field} -setup {
    reset_all
    set interactions [list [dict create \
        type hbond residA 10 chainA A resnameA SER \
        residB 25 chainB B resnameB LYS \
        key "A:10-B:25"]]
    ::Interactions::Data::store interactions $interactions
    set tmpfile [file join [file dirname [info script]] _test_csv_no_pers.csv]
} -body {
    ::Interactions::Export::CSV::export_table $tmpfile
    set fp [open $tmpfile r]
    gets $fp  ;# header
    set row [gets $fp]
    close $fp
    # Persistence field (column 7) should be empty
    set fields [split $row ","]
    set pers [lindex $fields 7]
    # Should be empty string, not an error
    expr {$pers eq ""}
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

test gap_csv_missing_contact_type {CSV export handles missing contact_type field} -setup {
    reset_all
    set interactions [list [dict create \
        type salt residA 15 chainA A resnameA ASP \
        residB 25 chainB B resnameB LYS \
        persistence 80.0 \
        key "A:15-B:25"]]
    ::Interactions::Data::store interactions $interactions
    set tmpfile [file join [file dirname [info script]] _test_csv_no_ct.csv]
} -body {
    ::Interactions::Export::CSV::export_table $tmpfile
    set fp [open $tmpfile r]
    gets $fp  ;# header
    set row [gets $fp]
    close $fp
    # contact_type field (column 8) should be empty for salt bridges
    set fields [split $row ","]
    set ct [lindex $fields 8]
    expr {$ct eq ""}
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

################################################################################
# E) Validation: selB 0 atoms (not self mode)
################################################################################

test gap_validate_selB_zero_atoms {Selection B with 0 atoms returns 0} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain Z"
    ::Interactions::Config::setval selfMode 0
} -body {
    # "chain Z" will match 0 atoms in our test protein
    ::Interactions::Validation::validate_before_analysis
} -result 0

test gap_validate_selA_zero_atoms {Selection A valid syntax but 0 atoms returns 0} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::Interactions::Config::setval selectionA "chain Z"
    ::Interactions::Config::setval selfMode 1
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

################################################################################
# E) Validation: validate_before_analysis with self mode and valid selB
################################################################################

test gap_validate_self_mode_skips_selB {Self mode skips selection B validation} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB ""
    ::Interactions::Config::setval selfMode 1
} -body {
    # Should pass despite empty selB because self mode uses selA for both
    ::Interactions::Validation::validate_before_analysis
} -result 1

################################################################################
# F) Observer: multiple observers, first errors, second still fires
################################################################################

test gap_observer_error_doesnt_block_others {Observer error doesn't block subsequent observers} -setup {
    reset_data
    set ::obs_results {}
    proc obs_bad {type data} { error "I crash" }
    proc obs_good {type data} { lappend ::obs_results "fired" }
    ::Interactions::Data::add_observer obs_bad
    ::Interactions::Data::add_observer obs_good
} -body {
    ::Interactions::Data::store interactions {test}
    # obs_good should still fire despite obs_bad crashing
    set ::obs_results
} -cleanup {
    ::Interactions::Data::remove_observer obs_bad
    ::Interactions::Data::remove_observer obs_good
    rename obs_bad ""
    rename obs_good ""
} -result {fired}

################################################################################
# Config: get active selections with modifiers in edge cases
################################################################################

test gap_active_sel_empty_with_modifier {Empty base selection with modifier returns empty} -body {
    ::Interactions::Config::setval selectionA ""
    ::Interactions::Config::setval selectionModifierA "backbone"
    ::Interactions::Config::get_active_selection_a
} -result ""

test gap_active_selB_self_mode {Self mode returns selA for selB} -body {
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::get_active_selection_b
} -result "chain A"

test gap_active_selB_empty_not_self {Empty selB returns empty when not self mode} -body {
    ::Interactions::Config::setval selectionB ""
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::get_active_selection_b
} -result ""

################################################################################
# Config: fingerprint stability and change detection
################################################################################

test gap_config_change_detection_no_previous {First check shows changed} -setup {
    reset_config
    ::Interactions::Config::clear_config_cache "interactions"
} -body {
    lassign [::Interactions::Config::check_config_changed "interactions"] changed fp
    set changed
} -result 1

test gap_config_change_detection_after_mark {No change after marking} -setup {
    reset_config
} -body {
    ::Interactions::Config::mark_config_calculated "interactions"
    lassign [::Interactions::Config::check_config_changed "interactions"] changed fp
    set changed
} -result 0

test gap_config_change_detection_after_edit {Change detected after config edit} -setup {
    reset_config
    ::Interactions::Config::mark_config_calculated "interactions"
} -body {
    ::Interactions::Config::setval hbondDist 5.0
    lassign [::Interactions::Config::check_config_changed "interactions"] changed fp
    set changed
} -result 1

################################################################################
# Analysis: analyze_single_frame basic test
################################################################################

test gap_single_frame_returns_all_keys {analyze_single_frame returns expected keys} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 [list {9} {24}]
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    set keys_present 1
    foreach k {hbonds saltbridges contacts all_interactions} {
        if {![dict exists $results $k]} { set keys_present 0 }
    }
    set keys_present
} -result 1

################################################################################
# Analysis: trajectory with timing enabled
################################################################################

test gap_trajectory_with_timing {Analysis succeeds with timing enabled} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 1
    for {set f 0} {$f < 2} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        ::MockVMD::set_measure_contacts_for_frame $f {{} {}}
    }
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    expr {[llength [dict get $results interactions]] > 0}
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

################################################################################
# Filtering: interactions with missing persistence field
################################################################################

test gap_filter_no_persistence {Filtering skips interactions without persistence} -setup {
    reset_all
    set interactions [list \
        [dict create type hbond key "k1"] \
        [dict create type salt persistence 50.0 key "k2"]]
    ::Interactions::Data::store interactions $interactions
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 100.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    # hbond without persistence should still be included (no persistence check applies)
    llength $filtered
} -result 2

test gap_filter_heatmap_no_persistence {Heatmap filtering with missing persistence} -setup {
    reset_all
    set interactions [list \
        [dict create type hbond key "k1"] \
        [dict create type salt persistence 50.0 key "k2"]]
    ::Interactions::Data::store interactions $interactions
    ::Interactions::Config::setval heatmapShowHbonds 1
    ::Interactions::Config::setval heatmapShowSalt 1
    ::Interactions::Config::setval heatmapShowContacts 1
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 100.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_heatmap]
    llength $filtered
} -result 2

################################################################################
# Colormap: darken_color edge cases
################################################################################

test gap_darken_black {Darkening black stays black} -body {
    ::Interactions::ColorMap::darken_color "#000000" 0.5
} -result "#000000"

test gap_darken_white_to_gray {Darkening white by 0.5 gives gray} -body {
    set result [::Interactions::ColorMap::darken_color "#ffffff" 0.5]
    scan $result "#%2x%2x%2x" r g b
    # Should be roughly half brightness
    expr {$r > 100 && $r < 150}
} -result 1

################################################################################
# Mock VMD: verify frame tracking
################################################################################

test gap_mock_frame_tracking {Mock tracks current analysis frame correctly} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10 frame 0 numatoms 42
} -body {
    set sel [atomselect 0 "protein"]
    $sel frame 5
    set tracked $::MockVMD::current_analysis_frame
    $sel delete
    set tracked
} -result 5

################################################################################
# Config: get returns empty for unknown key
################################################################################

test gap_config_get_unknown {Get unknown config key returns empty} -body {
    ::Interactions::Config::get "totally_unknown_key_xyz"
} -result ""

# ---- Run all tests ----
cleanupTests

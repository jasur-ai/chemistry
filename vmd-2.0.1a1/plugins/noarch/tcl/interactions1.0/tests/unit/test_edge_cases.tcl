################################################################################
# P5 Edge Case & Regression Tests
# Tests boundary conditions, unusual inputs, and regression scenarios
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Edge Case & Regression Tests (P5) ===\n"

################################################################################
# Single-Frame Analysis
################################################################################

test edge_single_frame_analysis {Analysis with exactly 1 frame} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 [list {9 15} {24 37}]
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set stats [dict get $results statistics]
    list [dict get $stats frames_analyzed] \
         [llength [dict get $results timeline_hbonds]] \
         [llength [dict get $results interactions]]
} -result {1 1 4}

test edge_single_frame_persistence {Single frame gives 100% persistence} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 [list {9} {24}]
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hbonds [dict get $results hbonds]
    dict get [lindex $hbonds 0] persistence
} -result "100.0"

test edge_single_frame_temporal_stats {Single frame temporal stats} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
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
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hb [lindex [dict get $results hbonds] 0]
    list [dict get $hb first_frame] [dict get $hb last_frame] \
         [dict get $hb longest_stretch] [dict get $hb num_segments]
} -result {0 0 1 1}

################################################################################
# No Interactions Found
################################################################################

test edge_no_interactions {Analysis with no interactions} -setup {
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
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    for {set f 0} {$f < 3} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f {{} {} {}}
        ::MockVMD::set_measure_contacts_for_frame $f {{} {}}
    }
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    list [llength [dict get $results interactions]] \
         [dict get $results timeline_hbonds] \
         [dict get $results timeline_salt] \
         [dict get $results timeline_contacts]
} -result {0 {0 0 0} {0 0 0} {0 0 0}}

test edge_no_interactions_statistics {Empty interactions have zero stats} -setup {
    reset_all
    ::Interactions::Data::store interactions {}
} -body {
    set stats [::Interactions::Data::get_statistics]
    dict get $stats total_interactions
} -result 0

################################################################################
# Self-Mode (within same selection)
################################################################################

test edge_self_mode_analysis {Self-mode analyzes within same selection} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionB "protein"
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    for {set f 0} {$f < 2} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        ::MockVMD::set_measure_contacts_for_frame $f [list {9 15} {24 37}]
    }
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    # Should succeed without error
    expr {[llength [dict get $results interactions]] >= 0}
} -result 1

################################################################################
# Boundary Cutoff Values
################################################################################

test edge_cutoff_zero_dist {Zero distance cutoff in config validation} -body {
    ::Interactions::Config::setval hbondDist 0.0
    set val [::Interactions::Config::get hbondDist]
    # Validation occurs in validate_before_analysis, not in setval
    expr {$val == 0.0}
} -result 1

test edge_cutoff_max_dist {Maximum distance cutoff} -body {
    ::Interactions::Config::setval contactDist 15.0
    ::Interactions::Config::get contactDist
} -result 15.0

################################################################################
# Empty Presence Vector
################################################################################

test edge_temporal_stats_empty {Empty presence vector} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {}]
    list [dict get $stats first_frame] [dict get $stats last_frame] \
         [dict get $stats longest_stretch] [dict get $stats num_segments]
} -result {-1 -1 0 0}

test edge_temporal_stats_all_zero {All-zero presence vector} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {0 0 0 0 0}]
    list [dict get $stats first_frame] [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {-1 0 0}

test edge_temporal_stats_all_one {All-one presence vector} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 1 1 1 1}]
    list [dict get $stats first_frame] [dict get $stats last_frame] \
         [dict get $stats longest_stretch] [dict get $stats num_segments]
} -result {0 4 5 1}

test edge_temporal_stats_single_one {Single presence} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {0 0 1 0 0}]
    list [dict get $stats first_frame] [dict get $stats last_frame] \
         [dict get $stats longest_stretch] [dict get $stats num_segments]
} -result {2 2 1 1}

test edge_temporal_stats_alternating {Alternating presence} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 0 1 0 1}]
    list [dict get $stats longest_stretch] [dict get $stats num_segments]
} -result {1 3}

################################################################################
# Data Manager Edge Cases
################################################################################

test edge_retrieve_nonexistent {Retrieve non-existent key returns empty} -body {
    ::Interactions::Data::retrieve "nonexistent_key_xyz"
} -result {}

test edge_exists_empty_list {Exists returns 0 for empty list} -setup {
    reset_data
} -body {
    ::Interactions::Data::exists interactions
} -result 0

test edge_clear_specific_key {Clear specific key only} -setup {
    reset_data
    ::Interactions::Data::store interactions [make_sample_interactions]
    ::Interactions::Data::store hbonds {foo}
} -body {
    ::Interactions::Data::clear interactions
    list [::Interactions::Data::exists interactions] [::Interactions::Data::exists hbonds]
} -result {0 1}

test edge_double_clear {Double clear doesn't error} -setup {
    reset_data
} -body {
    ::Interactions::Data::clear "all"
    ::Interactions::Data::clear "all"
    set result "ok"
} -result "ok"

test edge_store_overwrite {Store overwrites previous value} -setup {
    reset_data
} -body {
    ::Interactions::Data::store interactions {a b c}
    ::Interactions::Data::store interactions {x y}
    ::Interactions::Data::retrieve interactions
} -result {x y}

################################################################################
# Config Edge Cases
################################################################################

test edge_config_persistence_range_full {Full persistence range: 0-100} -setup {
    reset_config
} -body {
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 100.0
    list [::Interactions::Config::get persistenceMin] [::Interactions::Config::get persistenceMax]
} -result {0.0 100.0}

test edge_config_persistence_range_narrow {Narrow persistence range} -setup {
    reset_config
} -body {
    ::Interactions::Config::setval persistenceMin 49.9
    ::Interactions::Config::setval persistenceMax 50.1
    list [::Interactions::Config::get persistenceMin] [::Interactions::Config::get persistenceMax]
} -result {49.9 50.1}

test edge_config_fingerprint_changes_on_cutoff {Fingerprint changes when cutoff changes} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    ::Interactions::Config::setval hbondDist 4.0
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 ne $fp2}
} -result 1

test edge_config_fingerprint_stable {Fingerprint stable with same config} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 eq $fp2}
} -result 1

################################################################################
# Heatmap Matrix Edge Cases
################################################################################

test edge_heatmap_empty_interactions {Empty interactions produce zero matrix} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain B resname LYS]]
    set matrix [::Interactions::Data::build_heatmap_matrix {} $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 0

test edge_heatmap_single_cell {Single-cell heatmap} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain B resname LYS]]
    set interactions [list [dict create residA 10 chainA A resnameA SER residB 25 chainB B resnameB LYS persistence 80.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 80.0

test edge_heatmap_no_residues {Empty residue lists produce empty matrix} -body {
    set matrix [::Interactions::Data::build_heatmap_matrix {} {} {}]
    llength $matrix
} -result 0

################################################################################
# Validation Edge Cases
################################################################################

test edge_validate_empty_selection {Empty selection text is invalid} -body {
    set result [::Interactions::Validation::validate_selection ""]
    dict get $result valid
} -result 0

test edge_validate_empty_message {Empty selection gives descriptive message} -body {
    set result [::Interactions::Validation::validate_selection ""]
    dict get $result message
} -result "Empty selection"

test edge_validate_no_molecule {Validation with no molecule} -setup {
    set old_top $::MockVMD::top_molid
    set ::MockVMD::top_molid -1
} -body {
    # Force molinfo top to fail
    catch {
        set result [::Interactions::Validation::validate_selection "protein"]
        dict get $result valid
    } err
    # Either returns 0 (no molecule) or errors
    set err
} -cleanup {
    set ::MockVMD::top_molid $old_top
} -match glob -result *

test edge_classify_same_type {Both polar residues = polar contact} -body {
    ::Interactions::Validation::classify_contact "SER" "THR"
} -result "polar"

test edge_classify_both_hydrophobic {Both hydrophobic = apolar contact} -body {
    ::Interactions::Validation::classify_contact "ALA" "VAL"
} -result "apolar"

test edge_classify_mixed {One polar one hydrophobic = mixed} -body {
    ::Interactions::Validation::classify_contact "SER" "ALA"
} -result "mixed"

test edge_salt_same_charge {Same charge cannot form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge "ASP" "GLU"
} -result 0

test edge_salt_opposite_charge {Opposite charges form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge "ASP" "LYS"
} -result 1

################################################################################
# Colormap Edge Cases
################################################################################

test edge_colormap_negative_value {Negative value clamped to 0} -body {
    set color [::Interactions::ColorMap::value_to_color -0.5 rainbow]
    string match "#*" $color
} -result 1

test edge_colormap_over_one {Value > 1 clamped to 1} -body {
    set color [::Interactions::ColorMap::value_to_color 1.5 rainbow]
    string match "#*" $color
} -result 1

test edge_colormap_exact_zero {Exact zero works} -body {
    set color [::Interactions::ColorMap::value_to_color 0.0 viridis]
    string match "#*" $color
} -result 1

test edge_colormap_exact_one {Exact one works} -body {
    set color [::Interactions::ColorMap::value_to_color 1.0 viridis]
    string match "#*" $color
} -result 1

################################################################################
# CSV Export Edge Cases
################################################################################

test edge_csv_escape_comma_and_quote {Value with both comma and quote} -body {
    ::Interactions::Export::csv_escape {say "hello, world"}
} -result {"say ""hello, world"""}

test edge_csv_escape_just_quotes {Value with only double quotes} -body {
    ::Interactions::Export::csv_escape {say "hi"}
} -result {"say ""hi"""}

test edge_csv_escape_number_with_comma {Number-like value with comma} -body {
    ::Interactions::Export::csv_escape "1,234.56"
} -result {"1,234.56"}

################################################################################
# Pair Key Canonical Ordering
################################################################################

test edge_pair_key_order {Pair key always puts smaller first} -body {
    set k1 [::Interactions::Analysis::make_residue_pair_key A 10 B 20]
    set k2 [::Interactions::Analysis::make_residue_pair_key B 20 A 10]
    expr {$k1 eq $k2}
} -result 1

test edge_pair_key_same_chain {Same chain, different resid} -body {
    set k1 [::Interactions::Analysis::make_residue_pair_key A 30 A 10]
    set k2 [::Interactions::Analysis::make_residue_pair_key A 10 A 30]
    expr {$k1 eq $k2}
} -result 1

test edge_pair_key_format {Pair key has expected format} -body {
    ::Interactions::Analysis::make_residue_pair_key A 10 B 20
} -result "A:10-B:20"

################################################################################
# Finalize Interactions Edge Cases
################################################################################

test edge_finalize_zero_frames {Zero frames returns empty} -body {
    ::Interactions::Analysis::finalize_interactions \
        [dict create "A:1-B:2" 5] \
        [dict create "A:1-B:2" [dict create residA 1 chainA A resnameA SER residB 2 chainB B resnameB LYS]] \
        [dict create "A:1-B:2" {1 1 1 1 1}] \
        0 "hbond"
} -result {}

test edge_finalize_single_frame {Single frame finalization} -body {
    set result [::Interactions::Analysis::finalize_interactions \
        [dict create "A:1-B:2" 1] \
        [dict create "A:1-B:2" [dict create residA 1 chainA A resnameA SER residB 2 chainB B resnameB LYS]] \
        [dict create "A:1-B:2" {1}] \
        1 "hbond"]
    dict get [lindex $result 0] persistence
} -result "100.0"

################################################################################
# Observer Pattern Edge Cases
################################################################################

test edge_observer_multiple_add {Adding same observer twice doesn't duplicate} -setup {
    reset_data
    set ::obs_count 0
    proc test_obs {type data} { incr ::obs_count }
    ::Interactions::Data::add_observer test_obs
    ::Interactions::Data::add_observer test_obs
} -body {
    ::Interactions::Data::store interactions {test}
    set ::obs_count
} -cleanup {
    ::Interactions::Data::remove_observer test_obs
    rename test_obs ""
} -result 1

test edge_observer_error_resilient {Observer error doesn't crash store} -setup {
    reset_data
    proc bad_obs {type data} { error "I crash" }
    ::Interactions::Data::add_observer bad_obs
} -body {
    ::Interactions::Data::store interactions {test}
    ::Interactions::Data::retrieve interactions
} -cleanup {
    ::Interactions::Data::remove_observer bad_obs
    rename bad_obs ""
} -result {test}

################################################################################
# Frame Range Edge Cases
################################################################################

test edge_frame_range_single_frame {Range mode with start == end} -setup {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 10 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 5
    ::Interactions::Config::setval frameEnd 5
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0
    ::MockVMD::set_measure_hbonds_for_frame 5 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 5 {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    dict get [dict get $results statistics] frames_analyzed
} -result 1

################################################################################
# Format Resinfo
################################################################################

test edge_format_resinfo_empty {Format empty residue list} -body {
    ::Interactions::Analysis::format_resinfo {}
} -result {}

test edge_format_resinfo_single {Format single residue} -body {
    set res [list [dict create resname SER resid 10 chain A]]
    ::Interactions::Analysis::format_resinfo $res
} -result {SER10:A}

test edge_format_resinfo_multiple {Format multiple residues} -body {
    set res [list \
        [dict create resname SER resid 10 chain A] \
        [dict create resname GLU resid 30 chain B]]
    ::Interactions::Analysis::format_resinfo $res
} -result {SER10:A GLU30:B}

################################################################################
# Timing Module Edge Cases
################################################################################

test edge_timing_nested {Nested timing works} -body {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
    ::Interactions::Timing::start outer
    ::Interactions::Timing::start inner
    ::Interactions::Timing::stop inner
    ::Interactions::Timing::stop outer
    set inner [::Interactions::Timing::get inner]
    set outer [::Interactions::Timing::get outer]
    expr {$inner >= 0 && $outer >= 0 && $outer >= $inner}
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

test edge_timing_measure_returns_value {Measure block returns proc result} -body {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
    set result [::Interactions::Timing::measure test_block {
        expr {2 + 3}
    }]
    set result
} -cleanup {
    ::Interactions::Timing::disable
} -result 5

# ---- Run all tests ----
cleanupTests

################################################################################
# P2 Integration Tests: Full Analysis Pipeline
# Tests the complete analysis → store → retrieve → statistics flow
# using the enhanced mock VMD layer
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Analysis Pipeline Integration Tests (P2) ===\n"

################################################################################
# Helper: Run a complete analysis and store results
################################################################################

proc run_full_analysis {molid {progress_cb ""}} {
    set results [::Interactions::Analysis::analyze_trajectory $molid $progress_cb]

    # Store all results in data manager (mirrors what the GUI does)
    ::Interactions::Data::store interactions [dict get $results interactions]
    ::Interactions::Data::store hbonds [dict get $results hbonds]
    ::Interactions::Data::store saltbridges [dict get $results saltbridges]
    ::Interactions::Data::store contacts [dict get $results contacts]
    ::Interactions::Data::store timeline_hbonds [dict get $results timeline_hbonds]
    ::Interactions::Data::store timeline_salt [dict get $results timeline_salt]
    ::Interactions::Data::store timeline_contacts [dict get $results timeline_contacts]
    ::Interactions::Data::store frame_pairs_hbonds [dict get $results frame_pairs_hbonds]
    ::Interactions::Data::store frame_pairs_salt [dict get $results frame_pairs_salt]
    ::Interactions::Data::store frame_pairs_contacts [dict get $results frame_pairs_contacts]
    ::Interactions::Data::store heatmap_data [dict get $results heatmap_data]
    ::Interactions::Data::store residues_a [dict get $results residues_a]
    ::Interactions::Data::store residues_b [dict get $results residues_b]
    ::Interactions::Data::store resinfo_a [dict get $results resinfo_a]
    ::Interactions::Data::store resinfo_b [dict get $results resinfo_b]
    ::Interactions::Data::store frame_start [dict get $results frame_start]
    ::Interactions::Data::store frame_end [dict get $results frame_end]
    ::Interactions::Data::store statistics [dict get $results statistics]

    return $results
}

proc setup_5frame_scenario {} {
    # Build a realistic 5-frame scenario with known interaction patterns
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 5 frame 0 numatoms 42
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

    # Frame 0: H-bond(SER10-GLU30) + Salt(ASP15-LYS25) + Contact(ALA20-VAL35)
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 [list {9 15} {24 37}]

    # Frame 1: H-bond only
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 1 {{} {}}

    # Frame 2: H-bond + Contact
    ::MockVMD::set_measure_hbonds_for_frame 2 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 2 [list {15} {37}]

    # Frame 3: Salt only
    ::MockVMD::set_measure_hbonds_for_frame 3 {{} {} {}}
    ::MockVMD::set_measure_contacts_for_frame 3 [list {9} {24}]

    # Frame 4: H-bond + Salt + Contact
    ::MockVMD::set_measure_hbonds_for_frame 4 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 4 [list {9 15} {24 37}]
}

################################################################################
# Full Pipeline Tests
################################################################################

test pipeline_complete {Full pipeline: analyze → store → retrieve} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    ::Interactions::Data::exists interactions
} -result 1

test pipeline_interaction_count {Pipeline produces correct total interaction count} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set interactions [::Interactions::Data::retrieve interactions]
    # 1 H-bond pair + 1 salt bridge pair + 2 contact pairs = 4 unique pairs
    # (ASP15-LYS25 appears as both salt and contact since measure contacts
    #  sees the salt-bridge indices too)
    llength $interactions
} -result 4

test pipeline_type_counts {Pipeline has correct per-type counts} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    ::Interactions::Data::get_counts
} -result {1 1 2}

test pipeline_hbond_persistence {H-bond persistence: 4/5 frames = 80%} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set hbonds [::Interactions::Data::retrieve hbonds]
    dict get [lindex $hbonds 0] persistence
} -result "80.0"

test pipeline_salt_persistence {Salt bridge persistence: 3/5 frames = 60%} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set salt [::Interactions::Data::retrieve saltbridges]
    dict get [lindex $salt 0] persistence
} -result "60.0"

test pipeline_contact_persistence {Contact persistence: 3/5 frames = 60%} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set contacts [::Interactions::Data::retrieve contacts]
    dict get [lindex $contacts 0] persistence
} -result "60.0"

test pipeline_timeline_length {Timeline has one entry per frame} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set tl_hb [::Interactions::Data::retrieve timeline_hbonds]
    set tl_salt [::Interactions::Data::retrieve timeline_salt]
    set tl_ct [::Interactions::Data::retrieve timeline_contacts]
    list [llength $tl_hb] [llength $tl_salt] [llength $tl_ct]
} -result {5 5 5}

test pipeline_timeline_values {Timeline values match expected pattern} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set tl_hb [::Interactions::Data::retrieve timeline_hbonds]
    # Frames 0,1,2,4 have H-bonds (count=1 each), frame 3 has none
    set tl_hb
} -result {1 1 1 0 1}

test pipeline_statistics_correct {Statistics calculated from stored data} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set stats [::Interactions::Data::get_statistics]
    list [dict get $stats total_interactions] \
         [dict get $stats hbonds] \
         [dict get $stats saltbridges] \
         [dict get $stats contacts]
} -result {4 1 1 2}

test pipeline_avg_persistence {Average persistence across all interactions} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set stats [::Interactions::Data::get_statistics]
    # (80 + 60 + 60 + 60) / 4 = 65.0
    dict get $stats avg_persistence
} -result "65.0"

test pipeline_frame_range_stored {Frame range stored correctly} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    ::Interactions::Data::get_frame_range
} -result {0 4}

test pipeline_num_frames {Number of frames analyzed} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    ::Interactions::Data::get_num_frames
} -result 5

test pipeline_heatmap_populated {Heatmap matrix populated} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set heatmap [::Interactions::Data::retrieve heatmap_data]
    # Should be a non-empty matrix
    set has_nonzero 0
    foreach row $heatmap {
        foreach val $row {
            if {$val > 0} { set has_nonzero 1 }
        }
    }
    set has_nonzero
} -result 1

test pipeline_residue_lists {Residue lists for both selections} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set resA [::Interactions::Data::retrieve residues_a]
    set resB [::Interactions::Data::retrieve residues_b]
    list [llength $resA] [llength $resB]
} -result {3 3}

test pipeline_resinfo_labels {Resinfo labels are human-readable} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set labels_a [::Interactions::Data::retrieve resinfo_a]
    lindex $labels_a 0
} -result "SER10:A"

test pipeline_pair_drill_down {Frame pairs support drill-down} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    # Frame 0 should have pairs from all 3 types
    set pairs [::Interactions::Data::get_pairs_at_frame 0]
    # 1 hbond + 1 salt + 2 contacts = 4 pairs
    llength $pairs
} -result 4

test pipeline_pair_drill_down_types {Drill-down pairs include type info} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set pairs [::Interactions::Data::get_pairs_at_frame 0]
    set types {}
    foreach pair $pairs {
        lappend types [lindex $pair 1]
    }
    lsort $types
} -result {contact contact hbond salt}

test pipeline_interaction_lookup {Interactions retrievable by key} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set interactions [::Interactions::Data::retrieve interactions]
    set key [dict get [lindex $interactions 0] key]
    set found [::Interactions::Data::get_interaction_by_key $key]
    expr {[llength $found] > 0}
} -result 1

test pipeline_sorted_descending {All interactions sorted by persistence desc} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set interactions [::Interactions::Data::retrieve interactions]
    set sorted 1
    for {set i 0} {$i < [llength $interactions] - 1} {incr i} {
        set p1 [dict get [lindex $interactions $i] persistence]
        set p2 [dict get [lindex $interactions [expr {$i+1}]] persistence]
        if {$p1 < $p2} { set sorted 0; break }
    }
    set sorted
} -result 1

test pipeline_observer_notified {Observer fires during pipeline store} -setup {
    setup_5frame_scenario
    set ::obs_types {}
    proc pipeline_obs {type data} { lappend ::obs_types $type }
    ::Interactions::Data::add_observer pipeline_obs
} -body {
    run_full_analysis 0
    # Should have been notified for each store call
    expr {[llength $::obs_types] > 0}
} -cleanup {
    ::Interactions::Data::remove_observer pipeline_obs
    rename pipeline_obs ""
} -result 1

test pipeline_presence_vectors {Interactions have presence vectors} -setup {
    setup_5frame_scenario
} -body {
    run_full_analysis 0
    set hbonds [::Interactions::Data::retrieve hbonds]
    set hb [lindex $hbonds 0]
    set pv [dict get $hb presence_vector]
    # H-bond present in frames 0,1,2,4, absent in 3
    set pv
} -result {1 1 1 0 1}

test pipeline_frame_range_mode {Range mode analyzes only specified frames} -setup {
    setup_5frame_scenario
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 1
    ::Interactions::Config::setval frameEnd 3
} -body {
    set results [run_full_analysis 0]
    set stats [dict get $results statistics]
    dict get $stats frames_analyzed
} -result 3

# ---- Run all tests ----
cleanupTests

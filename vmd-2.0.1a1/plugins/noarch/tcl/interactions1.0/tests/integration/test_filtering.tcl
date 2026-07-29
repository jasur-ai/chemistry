################################################################################
# P2 Integration Tests: Runtime Filtering
# Tests type filtering and persistence range filtering on stored data
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Filtering Integration Tests (P2) ===\n"

################################################################################
# Helper: Set up analyzed data for filtering tests
################################################################################

proc setup_filtering_data {} {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 10 frame 0 numatoms 42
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
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 100.0
    ::Interactions::Config::setval heatmapShowHbonds 1
    ::Interactions::Config::setval heatmapShowSalt 1
    ::Interactions::Config::setval heatmapShowContacts 1

    # H-bond: present in 8/10 frames = 80%
    for {set f 0} {$f < 10} {incr f} {
        if {$f < 8} {
            ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        } else {
            ::MockVMD::set_measure_hbonds_for_frame $f {{} {} {}}
        }
    }

    # Salt: present in 3/10 frames = 30%
    # Contact: present in 5/10 frames = 50%
    for {set f 0} {$f < 10} {incr f} {
        set salt_idx {}
        set salt_idx2 {}
        set cont_idx {}
        set cont_idx2 {}
        if {$f < 3} {
            lappend salt_idx 9
            lappend salt_idx2 24
        }
        if {$f < 5} {
            lappend cont_idx 15
            lappend cont_idx2 37
        }
        set all_idx1 [concat $salt_idx $cont_idx]
        set all_idx2 [concat $salt_idx2 $cont_idx2]
        ::MockVMD::set_measure_contacts_for_frame $f [list $all_idx1 $all_idx2]
    }

    # Run the analysis
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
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
    ::Interactions::Data::store statistics [dict get $results statistics]
}

################################################################################
# Verify Base Data
################################################################################

test filter_base_data {Base data has 4 interactions at expected persistence} -setup {
    setup_filtering_data
} -body {
    set interactions [::Interactions::Data::retrieve interactions]
    set types {}
    foreach i $interactions {
        lappend types "[dict get $i type]=[dict get $i persistence]"
    }
    lsort $types
} -result {contact=30.0 contact=50.0 hbond=80.0 salt=30.0}

################################################################################
# Type Filtering (for pair timeline / heatmap)
################################################################################

test filter_hide_hbonds {Hiding H-bonds excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showHbonds 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact contact salt}

test filter_hide_salt {Hiding salt bridges excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showSalt 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact contact hbond}

test filter_hide_contacts {Hiding contacts excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showContacts 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {hbond salt}

test filter_hide_all_types {Hiding all types returns empty} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showHbonds 0
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
} -body {
    llength [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
} -result 0

test filter_show_all_types {Showing all types returns all} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
} -body {
    llength [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
} -result 4

################################################################################
# Heatmap Type Filtering (uses separate config keys)
################################################################################

test heatmap_filter_hide_hbonds {Heatmap: hiding H-bonds excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval heatmapShowHbonds 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_heatmap]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    expr {[lsearch $types "hbond"] < 0}
} -result 1

test heatmap_filter_hide_salt {Heatmap: hiding salt excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval heatmapShowSalt 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_heatmap]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    expr {[lsearch $types "salt"] < 0}
} -result 1

test heatmap_filter_hide_contacts {Heatmap: hiding contacts excludes them} -setup {
    setup_filtering_data
    ::Interactions::Config::setval heatmapShowContacts 0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_heatmap]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    expr {[lsearch $types "contact"] < 0}
} -result 1

################################################################################
# Persistence Range Filtering
################################################################################

test filter_persistence_min_50 {Min persistence 50% filters out salt (30%) and contact ASP15-LYS25 (30%)} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMin 50.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact hbond}

test filter_persistence_min_60 {Min persistence 60% keeps only H-bond (80%)} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMin 60.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {hbond}

test filter_persistence_max_50 {Max persistence 50% keeps salt (30%) and both contacts (30%, 50%)} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMax 50.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact contact salt}

test filter_persistence_max_40 {Max persistence 40% keeps salt (30%) and contact ASP15-LYS25 (30%)} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMax 40.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact salt}

test filter_persistence_range_40_60 {Range 40-60% keeps contact ALA20-VAL35 (50%) only} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMin 40.0
    ::Interactions::Config::setval persistenceMax 60.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    lsort $types
} -result {contact}

test filter_persistence_range_impossible {Impossible range returns nothing} -setup {
    setup_filtering_data
    ::Interactions::Config::setval persistenceMin 90.0
    ::Interactions::Config::setval persistenceMax 100.0
} -body {
    llength [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
} -result 0

################################################################################
# Combined Type + Persistence Filtering
################################################################################

test filter_combined_type_and_persistence {Type + persistence combined} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval persistenceMin 60.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    # Salt hidden, persistence >= 60 removes both contacts (30%, 50%), only H-bond (80%) remains
    lsort $types
} -result {hbond}

test filter_heatmap_combined {Heatmap type + persistence combined} -setup {
    setup_filtering_data
    ::Interactions::Config::setval heatmapShowContacts 0
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 50.0
} -body {
    set filtered [::Interactions::Data::get_filtered_interactions_for_heatmap]
    set types {}
    foreach i $filtered { lappend types [dict get $i type] }
    # Contacts hidden, max 50% removes H-bond (80%), only salt (30%) remains
    lsort $types
} -result {salt}

################################################################################
# Filter Reset
################################################################################

test filter_reset_shows_all {Resetting filters shows all interactions} -setup {
    setup_filtering_data
    ::Interactions::Config::setval showHbonds 0
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval persistenceMin 90.0
} -body {
    # Reset to defaults
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval persistenceMin 0.0
    ::Interactions::Config::setval persistenceMax 100.0
    llength [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
} -result 4

# ---- Run all tests ----
cleanupTests

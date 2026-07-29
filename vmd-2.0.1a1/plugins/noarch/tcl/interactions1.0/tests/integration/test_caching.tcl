################################################################################
# P2 Integration Tests: Per-Molecule Caching
# Tests cache store, load, invalidation, and multi-molecule isolation
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Caching Integration Tests (P2) ===\n"

################################################################################
# Helper
################################################################################

proc setup_and_run_analysis {molid} {
    set results [::Interactions::Analysis::analyze_trajectory $molid ""]

    # Cache results
    ::Interactions::Data::cache_results $molid $results

    # Store to active storage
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

proc setup_standard_scenario {} {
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

    # Frame 0-2: H-bond present
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts {{} {}}
}

################################################################################
# Cache Store and Load
################################################################################

test cache_write_on_analysis {Analysis results cached for molecule} -setup {
    setup_standard_scenario
} -body {
    setup_and_run_analysis 0
    ::Interactions::Data::has_cached 0
} -result 1

test cache_load_restores_interactions {Cache load restores correct interaction count} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    # Clear active storage
    ::Interactions::Data::clear interactions
} -body {
    set loaded [::Interactions::Data::load_from_cache 0]
    set interactions [::Interactions::Data::retrieve interactions]
    list $loaded [llength $interactions]
} -result {1 1}

test cache_load_restores_timeline {Cache load restores timeline data} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Data::clear timeline_hbonds
} -body {
    ::Interactions::Data::load_from_cache 0
    set tl [::Interactions::Data::retrieve timeline_hbonds]
    llength $tl
} -result 3

test cache_load_restores_heatmap {Cache load restores heatmap data} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Data::clear heatmap_data
} -body {
    ::Interactions::Data::load_from_cache 0
    ::Interactions::Data::exists heatmap_data
} -result 1

test cache_load_restores_statistics {Cache load restores statistics} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Data::clear statistics
} -body {
    ::Interactions::Data::load_from_cache 0
    ::Interactions::Data::get_num_frames
} -result 3

################################################################################
# Cache Invalidation
################################################################################

test cache_invalid_on_cutoff_change {Cache miss when H-bond cutoff changes} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval hbondDist 5.0
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_invalid_on_selection_change {Cache miss when selection changes} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval selectionA "resname ALA"
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_invalid_on_mode_change {Cache miss when analysis mode changes} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 0
    ::Interactions::Config::setval frameEnd 1
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_invalid_on_modifier_change {Cache miss when selection modifier changes} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval selectionModifierA "backbone"
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_invalid_on_selfmode_toggle {Cache miss when self mode toggled} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval selfMode 1
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_invalid_on_detailed_mode {Cache miss when detailed H-bond mode toggled} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Config::setval hbondDetailedMode 1
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_valid_same_config {Cache hit when config unchanged} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 1

################################################################################
# Multi-Molecule Cache Isolation
################################################################################

test cache_multi_mol_separate {Different molecules have separate caches} -setup {
    setup_standard_scenario
    # Add second molecule
    ::MockVMD::build_test_protein 1
    ::MockVMD::add_molecule 1 numframes 2 frame 0 numatoms 42
    ::MockVMD::add_atoms 1 [set ::MockVMD::atom_db(0)]

    setup_and_run_analysis 0
} -body {
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {1 0}

test cache_clear_one_preserves_other {Clearing one molecule preserves another} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    # Cache for mol 1
    ::MockVMD::build_test_protein 1
    ::MockVMD::add_molecule 1 numframes 2 frame 0 numatoms 42
    ::MockVMD::add_atoms 1 [set ::MockVMD::atom_db(0)]
    ::MockVMD::set_measure_hbonds {{} {} {}}
    set ::MockVMD::top_molid 1
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    # Can't easily run analysis for mol 1 with different top_molid,
    # so just cache some dummy data
    set dummy [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 1 statistics {}]
    ::Interactions::Data::cache_results 1 $dummy
} -body {
    ::Interactions::Data::clear_cache 0
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {0 1}

test cache_get_cached_molecules_list {get_cached_molecules lists all cached} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    set dummy [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 1 statistics {}]
    ::Interactions::Data::cache_results 2 $dummy
    ::Interactions::Data::cache_results 5 $dummy
} -body {
    ::Interactions::Data::get_cached_molecules
} -result {0 2 5}

test cache_clear_all_empties {Clear all cache empties everything} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    set dummy [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 1 statistics {}]
    ::Interactions::Data::cache_results 1 $dummy
} -body {
    ::Interactions::Data::clear_cache
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {0 0}

################################################################################
# Cache Consistency
################################################################################

test cache_preserves_persistence {Cached data has same persistence as original} -setup {
    setup_standard_scenario
    set results [setup_and_run_analysis 0]
    set orig_hbonds [dict get $results hbonds]
    set orig_pers [dict get [lindex $orig_hbonds 0] persistence]
    # Clear active storage
    ::Interactions::Data::clear interactions
    ::Interactions::Data::clear hbonds
} -body {
    ::Interactions::Data::load_from_cache 0
    set cached_hbonds [::Interactions::Data::retrieve hbonds]
    set cached_pers [dict get [lindex $cached_hbonds 0] persistence]
    expr {$orig_pers eq $cached_pers}
} -result 1

test cache_preserves_frame_range {Cached data has same frame range} -setup {
    setup_standard_scenario
    setup_and_run_analysis 0
    ::Interactions::Data::clear frame_start
    ::Interactions::Data::clear frame_end
} -body {
    ::Interactions::Data::load_from_cache 0
    ::Interactions::Data::get_frame_range
} -result {0 2}

# ---- Run all tests ----
cleanupTests

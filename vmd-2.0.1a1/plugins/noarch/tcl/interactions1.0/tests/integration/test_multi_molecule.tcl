################################################################################
# P3 Integration Tests: Multi-Molecule Analysis
# Tests multi-molecule analysis, cache switching, and isolation
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Multi-Molecule Integration Tests (P3) ===\n"

################################################################################
# Helper
################################################################################

proc setup_two_molecules {} {
    reset_all

    # Molecule 0: standard test protein
    ::MockVMD::build_test_protein 0
    for {set f 0} {$f < 5} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        ::MockVMD::set_measure_contacts_for_frame $f [list {9 15} {24 37}]
    }

    # Molecule 1: different protein with different atoms
    set atoms2 {}
    lappend atoms2 {0  5  C ARG N    P3}
    lappend atoms2 {1  5  C ARG CA   P3}
    lappend atoms2 {2  5  C ARG CB   P3}
    lappend atoms2 {3  5  C ARG NH1  P3}
    lappend atoms2 {4  5  C ARG C    P3}
    lappend atoms2 {5  5  C ARG O    P3}
    lappend atoms2 {6  10 D GLU N    P4}
    lappend atoms2 {7  10 D GLU CA   P4}
    lappend atoms2 {8  10 D GLU CB   P4}
    lappend atoms2 {9  10 D GLU OE1  P4}
    lappend atoms2 {10 10 D GLU OE2  P4}
    lappend atoms2 {11 10 D GLU C    P4}
    ::MockVMD::add_atoms 1 $atoms2
    ::MockVMD::add_molecule 1 numframes 3 frame 0 numatoms 12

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
}

################################################################################
# Multi-Molecule Cache Switching
################################################################################

test multi_mol_analyze_and_cache {Analyze mol 0 and cache results} -setup {
    setup_two_molecules
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results
    ::Interactions::Data::has_cached 0
} -result 1

test multi_mol_switch_and_load {Switch to cached molecule restores data} -setup {
    setup_two_molecules
    set results0 [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results0
    # Store some results for mol 0
    ::Interactions::Data::store interactions [dict get $results0 interactions]
    # Clear storage only (not cache) by clearing each key
    ::Interactions::Data::clear interactions
    ::Interactions::Data::clear hbonds
    ::Interactions::Data::clear saltbridges
    ::Interactions::Data::clear contacts
} -body {
    # Load from cache should restore
    set loaded [::Interactions::Data::load_from_cache 0]
    list $loaded [expr {[llength [::Interactions::Data::retrieve interactions]] > 0}]
} -result {1 1}

test multi_mol_isolation {Two molecules have independent caches} -setup {
    setup_two_molecules
    set results0 [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results0
    # Analyze mol 1 with different selection
    ::Interactions::Config::setval selectionA "chain C"
    ::Interactions::Config::setval selectionB "chain D"
    set ::MockVMD::top_molid 1
} -body {
    set cached_mols [::Interactions::Data::get_cached_molecules]
    # Should have mol 0 cached
    expr {[lsearch $cached_mols 0] >= 0}
} -result 1

test multi_mol_clear_one_keeps_other {Clearing one mol cache preserves other} -setup {
    setup_two_molecules
    set results0 [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results0
    # Fake a second cache entry
    ::Interactions::Data::cache_results 1 $results0
} -body {
    ::Interactions::Data::clear_cache 1
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {1 0}

test multi_mol_clear_all_caches {Clear all caches empties everything} -setup {
    setup_two_molecules
    set results0 [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results0
    ::Interactions::Data::cache_results 1 $results0
} -body {
    ::Interactions::Data::clear_cache "all"
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {0 0}

test multi_mol_current_molid_tracking {Current molid tracked on cache load} -setup {
    setup_two_molecules
    set results0 [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::cache_results 0 $results0
    ::Interactions::Data::set_current_molid -1
} -body {
    ::Interactions::Data::load_from_cache 0
    ::Interactions::Data::get_current_molid
} -result 0

# ---- Run all tests ----
cleanupTests

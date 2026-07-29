################################################################################
# P1 Unit Tests: Detection Algorithms (Mocked VMD)
# Tests detect_hbonds, detect_salt_bridges, detect_contacts,
# analyze_single_frame, and analyze_trajectory with realistic mock data
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Detection Algorithm Tests (P1) ===\n"

################################################################################
# Helper: Set up test protein and configure for analysis
################################################################################

proc setup_test_protein {} {
    reset_all
    ::MockVMD::build_test_protein 0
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
}

proc build_cache_for_test {} {
    # Build the static atom cache manually for detection functions
    # They expect the cache to be pre-populated
    set molid 0
    set selA [atomselect $molid "chain A"]
    set selB [atomselect $molid "chain B"]
    ::Interactions::Analysis::build_static_atom_cache $molid $selA $selB 1
    # Don't delete these yet - detection functions may need them
    return [list $selA $selB]
}

proc cleanup_sels {sels} {
    foreach s $sels {
        catch {$s delete}
    }
    ::Interactions::Analysis::clear_atom_cache
}

################################################################################
# H-bond Detection Tests
################################################################################

test detect_hbonds_basic {detect_hbonds finds H-bonds from measure output} -setup {
    setup_test_protein
    # Mock: donor=SER:OG(3) -> acceptor=GLU:OE1(31) with hydrogen(ignored)
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_hbonds_residue_info {H-bond has correct residue information} -setup {
    setup_test_protein
    # SER10:OG(3) donates to GLU30:OE1(31)
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    set hb [lindex $hbonds 0]
    list [dict get $hb residA] [dict get $hb chainA] [dict get $hb resnameA] \
         [dict get $hb residB] [dict get $hb chainB] [dict get $hb resnameB]
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result {10 A SER 30 B GLU}

test detect_hbonds_multiple {Multiple H-bonds detected} -setup {
    setup_test_protein
    # Two H-bonds: SER10:OG(3)->GLU30:OE1(31) and SER10:N(0)->VAL35:O(41)
    ::MockVMD::set_measure_hbonds [list {3 0} {31 41} {99 99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 2

test detect_hbonds_deduplicates_residue_pair {Same residue pair counted once in standard mode} -setup {
    setup_test_protein
    # Two atom-level H-bonds between same residue pair SER10-GLU30
    # OG(3)->OE1(31) and N(0)->OE2(32)
    ::MockVMD::set_measure_hbonds [list {3 0} {31 32} {99 99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_hbonds_detailed_keeps_atom_pairs {Detailed mode keeps atom-level H-bonds} -setup {
    setup_test_protein
    ::Interactions::Config::setval hbondDetailedMode 1
    # Two atom-level H-bonds: SER10:OG(3)->GLU30:OE1(31) and SER10:N(0)->GLU30:OE2(32)
    ::MockVMD::set_measure_hbonds [list {3 0} {31 32} {99 99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    ::Interactions::Config::setval hbondDetailedMode 0
    cleanup_sels [list $selA $selB]
} -result 2

test detect_hbonds_empty {No H-bonds when measure returns empty} -setup {
    setup_test_protein
    ::MockVMD::set_measure_hbonds {{} {} {}}
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 0

test detect_hbonds_self_mode {Self-mode H-bond detection (single selection)} -setup {
    setup_test_protein
    # Self-mode: within chain A only. SER10:OG(3)->ASP15:OD1(9)
    ::MockVMD::set_measure_hbonds [list {3} {9} {99}]
    set selA [atomselect 0 "chain A"]
    ::Interactions::Analysis::build_static_atom_cache 0 $selA $selA 0
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selA 3.5 120 0]
    set hb [lindex $hbonds 0]
    list [llength $hbonds] [dict get $hb residA] [dict get $hb residB]
} -cleanup {
    $selA delete
    ::Interactions::Analysis::clear_atom_cache
} -result {1 10 15}

test detect_hbonds_skips_uncached_atoms {Atoms not in cache are skipped} -setup {
    setup_test_protein
    # Index 999 doesn't exist in atom database
    ::MockVMD::set_measure_hbonds [list {3 999} {31 31} {99 99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    llength $hbonds
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_hbonds_includes_segname {H-bond records include segname} -setup {
    setup_test_protein
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    lassign [build_cache_for_test] selA selB
} -body {
    set hbonds [::Interactions::Analysis::detect_hbonds 0 $selA $selB 3.5 120 1]
    set hb [lindex $hbonds 0]
    list [dict get $hb segnameA] [dict get $hb segnameB]
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result {P1 P2}

################################################################################
# Salt Bridge Detection Tests
################################################################################

test detect_salt_basic {Salt bridge detected between ASP and LYS} -setup {
    setup_test_protein
    # measure contacts returns ASP15:OD1(9) <-> LYS25:NZ(24)
    ::MockVMD::set_measure_contacts [list {9} {24}]
    lassign [build_cache_for_test] selA selB
} -body {
    set salt [::Interactions::Analysis::detect_salt_bridges 0 $selA $selB 4.0 1]
    llength $salt
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_salt_residue_info {Salt bridge has correct residue info} -setup {
    setup_test_protein
    ::MockVMD::set_measure_contacts [list {9} {24}]
    lassign [build_cache_for_test] selA selB
} -body {
    set salt [::Interactions::Analysis::detect_salt_bridges 0 $selA $selB 4.0 1]
    set sb [lindex $salt 0]
    list [dict get $sb resnameA] [dict get $sb resnameB]
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result {ASP LYS}

test detect_salt_deduplicates {Multiple atom contacts in same salt bridge counted once} -setup {
    setup_test_protein
    # Two contacts between ASP15 and LYS25: OD1(9)-NZ(24) and OD2(10)-NZ(24)
    ::MockVMD::set_measure_contacts [list {9 10} {24 24}]
    lassign [build_cache_for_test] selA selB
} -body {
    set salt [::Interactions::Analysis::detect_salt_bridges 0 $selA $selB 4.0 1]
    llength $salt
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_salt_empty {No salt bridges when no contacts} -setup {
    setup_test_protein
    ::MockVMD::set_measure_contacts {{} {}}
    lassign [build_cache_for_test] selA selB
} -body {
    set salt [::Interactions::Analysis::detect_salt_bridges 0 $selA $selB 4.0 1]
    llength $salt
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 0

test detect_salt_skips_same_residue {Same-residue contact ignored in salt bridges} -setup {
    setup_test_protein
    # Contact within same residue ASP15: OD1(9)-OD2(10) - should be skipped
    ::MockVMD::set_measure_contacts [list {9} {10}]
    lassign [build_cache_for_test] selA selB
} -body {
    set salt [::Interactions::Analysis::detect_salt_bridges 0 $selA $selB 4.0 1]
    llength $salt
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 0

################################################################################
# Contact Detection Tests
################################################################################

test detect_contacts_basic {Contacts detected between non-adjacent residues} -setup {
    setup_test_protein
    # ALA20:CB(15) <-> VAL35:CB(37) -- different chains, resid gap > 1
    ::MockVMD::set_measure_contacts [list {15} {37}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    llength $contacts
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_contacts_classification {Contact includes contact_type} -setup {
    setup_test_protein
    # ALA20 (hydrophobic) <-> VAL35 (hydrophobic) -> apolar
    ::MockVMD::set_measure_contacts [list {15} {37}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    dict get [lindex $contacts 0] contact_type
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result "apolar"

test detect_contacts_polar {Polar contact classified correctly} -setup {
    setup_test_protein
    # SER10:OG(3) <-> LYS25:NZ(24) -> polar (both polar/charged)
    ::MockVMD::set_measure_contacts [list {3} {24}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    dict get [lindex $contacts 0] contact_type
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result "polar"

test detect_contacts_mixed {Mixed contact classified correctly} -setup {
    setup_test_protein
    # ALA20:CB(15, hydrophobic) <-> LYS25:NZ(24, charged/polar) -> mixed
    ::MockVMD::set_measure_contacts [list {15} {24}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    dict get [lindex $contacts 0] contact_type
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result "mixed"

test detect_contacts_skips_same_residue {Same-residue contact skipped} -setup {
    setup_test_protein
    # Contact within SER10: N(0)-OG(3)
    ::MockVMD::set_measure_contacts [list {0} {3}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    llength $contacts
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 0

test detect_contacts_skips_adjacent_same_chain {Adjacent residues in same chain skipped} -setup {
    setup_test_protein
    # SER10(resid=10)-ASP15(resid=15): diff > 1 => not adjacent, should be found
    # Need to test with actual adjacent residues. Let's add resid 11 neighbor.
    # Use existing: ALA20:C(16) has resid=20, but nearest same-chain is ASP15(resid=15)
    # diff = 5 > 1, so it would NOT be filtered. We need resid diff <= 1.
    # Our test protein doesn't have adjacent residues, so let's add some.
    reset_all
    set atoms {
        {0 10 A SER N P1}
        {1 10 A SER CA P1}
        {2 11 A THR N P1}
        {3 11 A THR CA P1}
        {4 20 A ALA CA P1}
    }
    ::MockVMD::add_atoms 0 $atoms
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 5
    # Contact between adjacent residues 10 and 11 in chain A
    ::MockVMD::set_measure_contacts [list {1} {2}]
    set selA [atomselect 0 "protein"]
    ::Interactions::Analysis::build_static_atom_cache 0 $selA $selA 0
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selA 4.5 0]
    llength $contacts
} -cleanup {
    $selA delete
    ::Interactions::Analysis::clear_atom_cache
} -result 0

test detect_contacts_allows_adjacent_different_chains {Adjacent resids in different chains allowed} -setup {
    reset_all
    set atoms {
        {0 10 A SER CA P1}
        {1 11 B THR CA P2}
    }
    ::MockVMD::add_atoms 0 $atoms
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 2
    ::MockVMD::set_measure_contacts [list {0} {1}]
    set selA [atomselect 0 "protein"]
    ::Interactions::Analysis::build_static_atom_cache 0 $selA $selA 0
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selA 4.5 0]
    llength $contacts
} -cleanup {
    $selA delete
    ::Interactions::Analysis::clear_atom_cache
} -result 1

test detect_contacts_deduplicates {Multiple atom contacts same pair counted once} -setup {
    setup_test_protein
    # Two atom contacts between ALA20 and VAL35
    ::MockVMD::set_measure_contacts [list {14 15} {37 38}]
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    llength $contacts
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 1

test detect_contacts_empty {No contacts when measure returns empty} -setup {
    setup_test_protein
    ::MockVMD::set_measure_contacts {{} {}}
    lassign [build_cache_for_test] selA selB
} -body {
    set contacts [::Interactions::Analysis::detect_contacts 0 $selA $selB 4.5 1]
    llength $contacts
} -cleanup {
    cleanup_sels [list $selA $selB]
} -result 0

################################################################################
# analyze_single_frame Tests
################################################################################

test single_frame_all_types {Single frame returns all interaction types} -setup {
    setup_test_protein
    ::Interactions::Config::setval analysisMode "current"
    # H-bond: SER10:OG(3)->GLU30:OE1(31)
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    # Salt: ASP15:OD1(9)<->LYS25:NZ(24), Contact: ALA20:CB(15)<->VAL35:CB(37)
    # Note: measure contacts returns ALL pairs, so salt bridge pair (9,24) also
    # appears as a general contact (ASP15-LYS25). This is realistic behavior.
    ::MockVMD::set_measure_contacts [list {9 15} {24 37}]
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    list [llength [dict get $results hbonds]] \
         [llength [dict get $results saltbridges]] \
         [llength [dict get $results contacts]]
} -result {1 1 2}

test single_frame_all_interactions {all_interactions combines types} -setup {
    setup_test_protein
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts [list {9 15} {24 37}]
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    # 1 hbond + 1 salt + 2 contacts = 4 total
    llength [dict get $results all_interactions]
} -result 4

test single_frame_type_tags {all_interactions items have correct type tags} -setup {
    setup_test_protein
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts [list {9 15} {24 37}]
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    set types {}
    foreach i [dict get $results all_interactions] {
        lappend types [dict get $i type]
    }
    lsort $types
} -result {contact contact hbond salt}

test single_frame_only_hbonds {Only H-bonds when others disabled} -setup {
    setup_test_protein
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
    ::MockVMD::set_measure_hbonds [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts [list {9 15} {24 37}]
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    list [llength [dict get $results hbonds]] \
         [llength [dict get $results saltbridges]] \
         [llength [dict get $results contacts]]
} -result {1 0 0}

test single_frame_no_types {No interactions when all types disabled} -setup {
    setup_test_protein
    ::Interactions::Config::setval showHbonds 0
    ::Interactions::Config::setval showSalt 0
    ::Interactions::Config::setval showContacts 0
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    llength [dict get $results all_interactions]
} -result 0

test single_frame_self_mode {Self-mode uses single selection} -setup {
    setup_test_protein
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval selectionA "protein"
    # Self-mode H-bond within selection
    ::MockVMD::set_measure_hbonds [list {3} {9} {99}]
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_single_frame 0 0]
    llength [dict get $results hbonds]
} -result 1

test single_frame_cleans_cache {Atom cache cleared after analysis} -setup {
    setup_test_protein
    ::MockVMD::set_measure_hbonds {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    ::Interactions::Analysis::analyze_single_frame 0 0
    # After analysis, cache should be clear
    set info [::Interactions::Analysis::get_static_atom_info 3]
    llength $info
} -result 0

################################################################################
# analyze_trajectory Tests
################################################################################

test trajectory_basic {Trajectory analysis over 3 frames} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 3 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    # Frame 0: H-bond present
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    # Frame 1: H-bond present
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    # Frame 2: H-bond absent
    ::MockVMD::set_measure_hbonds_for_frame 2 {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hbonds [dict get $results hbonds]
    set hb [lindex $hbonds 0]
    list [llength $hbonds] [dict get $hb frames_present]
} -result {1 2}

test trajectory_persistence {Persistence = 100 * frames_present / numFrames} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 5 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    # H-bond present in 3 out of 5 frames
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 {{} {} {}}
    ::MockVMD::set_measure_hbonds_for_frame 2 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 3 {{} {} {}}
    ::MockVMD::set_measure_hbonds_for_frame 4 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hb [lindex [dict get $results hbonds] 0]
    dict get $hb persistence
} -result "60.0"

test trajectory_temporal_stats {Trajectory interaction has temporal stats} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 5 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    # Pattern: 1 1 0 1 1 -> first=0, last=4, longest=2, segments=2
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 2 {{} {} {}}
    ::MockVMD::set_measure_hbonds_for_frame 3 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 4 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set hb [lindex [dict get $results hbonds] 0]
    list [dict get $hb first_frame] [dict get $hb last_frame] \
         [dict get $hb longest_stretch] [dict get $hb num_segments]
} -result {0 4 2 2}

test trajectory_timeline {Timeline data has per-frame counts} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 3 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3 0} {31 24} {99 99}]
    ::MockVMD::set_measure_hbonds_for_frame 2 {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    dict get $results timeline_hbonds
} -result {1 2 0}

test trajectory_frame_pairs {Per-frame pair keys tracked} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set fp [dict get $results frame_pairs_hbonds]
    # Frame 0 should have the pair key, frame 1 should be empty
    list [llength [dict get $fp 0]] [llength [dict get $fp 1]]
} -result {1 0}

test trajectory_heatmap_data {Trajectory produces heatmap matrix} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set heatmap [dict get $results heatmap_data]
    # Heatmap should be non-empty
    expr {[llength $heatmap] > 0}
} -result 1

test trajectory_statistics {Trajectory returns statistics} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set stats [dict get $results statistics]
    list [dict get $stats frames_analyzed] [dict get $stats total_hbonds]
} -result {2 1}

test trajectory_progress_callback {Progress callback invoked for each frame} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 3 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
    set ::progress_calls {}
    proc test_progress {current total} {
        lappend ::progress_calls [list $current $total]
    }
} -body {
    ::Interactions::Analysis::analyze_trajectory 0 test_progress
    llength $::progress_calls
} -cleanup {
    rename test_progress ""
} -result 3

test trajectory_sorted_by_persistence {Results sorted by persistence descending} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 4 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    # Hbond SER10-GLU30: present in 3/4 frames
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 2 [list {3} {31} {99}]
    ::MockVMD::set_measure_hbonds_for_frame 3 {{} {} {}}
    # Contact ALA20-VAL35: present in 1/4 frames
    ::MockVMD::set_measure_contacts_for_frame 0 [list {15} {37}]
    ::MockVMD::set_measure_contacts_for_frame 1 {{} {}}
    ::MockVMD::set_measure_contacts_for_frame 2 {{} {}}
    ::MockVMD::set_measure_contacts_for_frame 3 {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set interactions [dict get $results interactions]
    set p1 [dict get [lindex $interactions 0] persistence]
    set p2 [dict get [lindex $interactions 1] persistence]
    expr {$p1 >= $p2}
} -result 1

test trajectory_cleans_cache {Atom cache cleared after trajectory analysis} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    ::Interactions::Analysis::analyze_trajectory 0 ""
    llength [::Interactions::Analysis::get_static_atom_info 3]
} -result 0

test trajectory_residue_lists {Trajectory returns residue lists for A and B} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set resA [dict get $results residues_a]
    set resB [dict get $results residues_b]
    # chain A has 3 residues (SER10,ASP15,ALA20), chain B has 3 (LYS25,GLU30,VAL35)
    list [llength $resA] [llength $resB]
} -result {3 3}

test trajectory_resinfo_labels {Resinfo labels formatted correctly} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 1 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    ::MockVMD::set_measure_hbonds {{} {} {}}
    ::MockVMD::set_measure_contacts {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    lindex [dict get $results resinfo_a] 0
} -result "SER10:A"

test trajectory_multiple_types {Mixed interaction types in trajectory} -setup {
    setup_test_protein
    ::MockVMD::add_molecule 0 numframes 2 frame 0 numatoms 42
    ::Interactions::Config::setval analysisMode "all"
    # Frame 0: H-bond + salt + contacts (salt pair also appears as contact)
    ::MockVMD::set_measure_hbonds_for_frame 0 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 0 [list {9 15} {24 37}]
    # Frame 1: H-bond only
    ::MockVMD::set_measure_hbonds_for_frame 1 [list {3} {31} {99}]
    ::MockVMD::set_measure_contacts_for_frame 1 {{} {}}
} -body {
    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    set stats [dict get $results statistics]
    # Salt bridge pair (ASP15-LYS25) also detected as general contact
    list [dict get $stats total_hbonds] \
         [dict get $stats total_salt] \
         [dict get $stats total_contacts]
} -result {1 1 2}

# ---- Run all tests ----
cleanupTests

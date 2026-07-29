################################################################################
# Unit Tests: Analysis Module
# Tests helper functions, key generation, temporal stats, and finalization
# (Detection functions require VMD integration tests)
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Analysis Module Tests ===\n"

# ---- Residue Pair Key Generation ----

test pair_key_canonical_order {Pair key puts smaller chain:resid first} -body {
    ::Interactions::Analysis::make_residue_pair_key A 10 B 20
} -result "A:10-B:20"

test pair_key_reverse_order {Reverse input still produces canonical key} -body {
    ::Interactions::Analysis::make_residue_pair_key B 20 A 10
} -result "A:10-B:20"

test pair_key_same_chain_smaller_first {Same chain: smaller resid first} -body {
    ::Interactions::Analysis::make_residue_pair_key A 30 A 10
} -result "A:10-A:30"

test pair_key_same_chain_already_ordered {Same chain already ordered} -body {
    ::Interactions::Analysis::make_residue_pair_key A 10 A 30
} -result "A:10-A:30"

test pair_key_identical {Same residue returns consistent key} -body {
    ::Interactions::Analysis::make_residue_pair_key A 10 A 10
} -result "A:10-A:10"

# ---- Detailed H-bond Key Generation ----

test hbond_detailed_key_canonical {Detailed key has canonical order} -body {
    ::Interactions::Analysis::make_hbond_detailed_key A 10 N B 20 O
} -result "A:10:N|B:20:O"

test hbond_detailed_key_reverse {Reverse order produces same key} -body {
    ::Interactions::Analysis::make_hbond_detailed_key B 20 O A 10 N
} -result "A:10:N|B:20:O"

# ---- Interaction Key Generation ----

test interaction_key_standard {Standard mode uses residue pair key} -setup {
    reset_config
    ::Interactions::Config::setval hbondDetailedMode 0
} -body {
    set interaction [dict create residA 10 chainA A residB 25 chainB B]
    ::Interactions::Analysis::make_interaction_key $interaction
} -result "A:10-B:25"

test interaction_key_hbond_detailed {Detailed hbond mode includes atoms} -setup {
    reset_config
    ::Interactions::Config::setval hbondDetailedMode 1
} -body {
    set interaction [dict create residA 10 chainA A atomA N residB 25 chainB B atomB O]
    ::Interactions::Analysis::make_interaction_key $interaction "hbond"
} -result "A:10:N|B:25:O"

test interaction_key_hbond_not_detailed {Non-detailed hbond uses residue key} -setup {
    reset_config
    ::Interactions::Config::setval hbondDetailedMode 0
} -body {
    set interaction [dict create residA 10 chainA A atomA N residB 25 chainB B atomB O]
    ::Interactions::Analysis::make_interaction_key $interaction "hbond"
} -result "A:10-B:25"

test interaction_key_salt_ignores_detailed {Salt bridges ignore detailed mode} -setup {
    reset_config
    ::Interactions::Config::setval hbondDetailedMode 1
} -body {
    set interaction [dict create residA 10 chainA A residB 25 chainB B]
    ::Interactions::Analysis::make_interaction_key $interaction "salt"
} -result "A:10-B:25"

# ---- Temporal Statistics ----

test temporal_stats_basic {Basic presence vector stats} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 1 1 0 0 1 1}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {0 6 3 2}

test temporal_stats_all_present {All-ones: single continuous segment} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 1 1 1 1}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {0 4 5 1}

test temporal_stats_all_absent {All-zeros: no presence} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {0 0 0 0 0}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {-1 -1 0 0}

test temporal_stats_single_frame {Single frame present} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {0 0 1 0 0}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {2 2 1 1}

test temporal_stats_alternating {Alternating pattern} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 0 1 0 1}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {0 4 1 3}

test temporal_stats_trailing_stretch {Longest stretch at end} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1 0 0 1 1 1 1}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {0 6 4 2}

test temporal_stats_empty_vector {Empty vector} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {-1 -1 0 0}

test temporal_stats_single_element_present {Single element: present} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {1}]
    list [dict get $stats first_frame] \
         [dict get $stats last_frame] \
         [dict get $stats longest_stretch] \
         [dict get $stats num_segments]
} -result {0 0 1 1}

test temporal_stats_single_element_absent {Single element: absent} -body {
    set stats [::Interactions::Analysis::calculate_temporal_stats {0}]
    dict get $stats num_segments
} -result 0

# ---- Finalize Interactions ----

test finalize_empty {Empty counts returns empty list} -body {
    ::Interactions::Analysis::finalize_interactions \
        [dict create] [dict create] [dict create] 10 "hbond"
} -result {}

test finalize_zero_frames {Zero frames returns empty list} -body {
    ::Interactions::Analysis::finalize_interactions \
        [dict create A:1-A:5 3] \
        [dict create A:1-A:5 {residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL}] \
        [dict create A:1-A:5 {1 0 1}] \
        0 "hbond"
} -result {}

test finalize_persistence_calculation {Persistence = 100 * count/numFrames} -setup {
    reset_config
    ::Interactions::Config::setval hbondDetailedMode 0
} -body {
    set key "A:1-A:5"
    set counts [dict create $key 7]
    set data [dict create $key [dict create \
        residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL]]
    set presence [dict create $key {1 1 1 0 1 1 0 1 0 0}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 10 "hbond"]
    set interaction [lindex $result 0]
    dict get $interaction persistence
} -result "70.0"

test finalize_sets_type {Finalized interaction has correct type} -setup {
    reset_config
} -body {
    set key "A:1-A:5"
    set counts [dict create $key 5]
    set data [dict create $key [dict create \
        residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL]]
    set presence [dict create $key {1 1 1 1 1}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 5 "salt"]
    dict get [lindex $result 0] type
} -result "salt"

test finalize_sets_key {Finalized interaction has key field} -setup {
    reset_config
} -body {
    set key "A:1-A:5"
    set counts [dict create $key 5]
    set data [dict create $key [dict create \
        residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL]]
    set presence [dict create $key {1 1 1 1 1}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 5 "hbond"]
    dict get [lindex $result 0] key
} -result "A:1-A:5"

test finalize_frames_present {frames_present matches count} -setup {
    reset_config
} -body {
    set key "A:1-A:5"
    set counts [dict create $key 3]
    set data [dict create $key [dict create \
        residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL]]
    set presence [dict create $key {1 0 1 0 1}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 5 "contact"]
    dict get [lindex $result 0] frames_present
} -result 3

test finalize_temporal_stats_populated {Finalized interaction has temporal stats} -setup {
    reset_config
} -body {
    set key "A:1-A:5"
    set counts [dict create $key 4]
    set data [dict create $key [dict create \
        residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL]]
    set presence [dict create $key {1 1 0 1 1}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 5 "hbond"]
    set i [lindex $result 0]
    list [dict get $i first_frame] [dict get $i last_frame] \
         [dict get $i longest_stretch] [dict get $i num_segments]
} -result {0 4 2 2}

test finalize_multiple_pairs {Multiple pairs all finalized} -setup {
    reset_config
} -body {
    set counts [dict create A:1-A:5 3 A:2-A:6 7]
    set data [dict create \
        A:1-A:5 [dict create residA 1 chainA A resnameA SER residB 5 chainB A resnameB VAL] \
        A:2-A:6 [dict create residA 2 chainA A resnameA THR residB 6 chainB A resnameB LEU]]
    set presence [dict create \
        A:1-A:5 {1 0 1 0 1 0 0 0 0 0} \
        A:2-A:6 {1 1 1 1 1 1 1 0 0 0}]
    set result [::Interactions::Analysis::finalize_interactions $counts $data $presence 10 "contact"]
    llength $result
} -result 2

# ---- Persistence Comparison ----

test compare_by_persistence_greater {Higher persistence sorts first} -body {
    set a [dict create persistence 90.0]
    set b [dict create persistence 50.0]
    ::Interactions::Analysis::compare_by_persistence $a $b
} -result -1

test compare_by_persistence_less {Lower persistence sorts second} -body {
    set a [dict create persistence 30.0]
    set b [dict create persistence 80.0]
    ::Interactions::Analysis::compare_by_persistence $a $b
} -result 1

test compare_by_persistence_equal {Equal persistence returns 0} -body {
    set a [dict create persistence 50.0]
    set b [dict create persistence 50.0]
    ::Interactions::Analysis::compare_by_persistence $a $b
} -result 0

# ---- Residue Comparison ----

test compare_residues_chain_order {Chain A before chain B} -body {
    set a [dict create chain A resid 100]
    set b [dict create chain B resid 1]
    ::Interactions::Analysis::compare_residues $a $b
} -result -1

test compare_residues_same_chain_resid {Same chain: by resid} -body {
    set a [dict create chain A resid 10]
    set b [dict create chain A resid 20]
    ::Interactions::Analysis::compare_residues $a $b
} -result -10

test compare_residues_equal {Same chain and resid} -body {
    set a [dict create chain A resid 10]
    set b [dict create chain A resid 10]
    ::Interactions::Analysis::compare_residues $a $b
} -result 0

# ---- Format Resinfo ----

test format_resinfo_basic {format_resinfo produces labels} -body {
    set residues [list \
        [dict create resid 10 chain A resname SER] \
        [dict create resid 20 chain B resname ALA]]
    ::Interactions::Analysis::format_resinfo $residues
} -result {SER10:A ALA20:B}

test format_resinfo_empty {Empty list returns empty} -body {
    ::Interactions::Analysis::format_resinfo {}
} -result {}

# ---- Run all tests ----
cleanupTests

################################################################################
# Unit Tests: Data Manager Module
# Tests storage, observers, caching, statistics, and heatmap matrix building
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Data Manager Module Tests ===\n"

# ---- Basic Storage ----

test data_store_retrieve {store then retrieve returns same data} -setup {
    reset_all
} -body {
    set data [list {a 1} {b 2}]
    ::Interactions::Data::store interactions $data
    ::Interactions::Data::retrieve interactions
} -result {{a 1} {b 2}}

test data_retrieve_empty {retrieve on empty returns empty list} -setup {
    reset_all
} -body {
    ::Interactions::Data::retrieve interactions
} -result {}

test data_exists_false_initially {exists returns 0 for empty storage} -setup {
    reset_all
} -body {
    ::Interactions::Data::exists interactions
} -result 0

test data_exists_true_after_store {exists returns 1 after store} -setup {
    reset_all
} -body {
    ::Interactions::Data::store interactions [make_sample_interactions]
    ::Interactions::Data::exists interactions
} -result 1

test data_exists_false_empty_list {exists returns 0 for empty list data} -setup {
    reset_all
} -body {
    ::Interactions::Data::store interactions {}
    ::Interactions::Data::exists interactions
} -result 0

test data_clear_specific {clear specific type empties it} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    ::Interactions::Data::store hbonds {some_data}
} -body {
    ::Interactions::Data::clear interactions
    list [::Interactions::Data::exists interactions] [::Interactions::Data::exists hbonds]
} -result {0 1}

test data_clear_all {clear all empties everything} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    ::Interactions::Data::store hbonds {some_data}
    ::Interactions::Data::store saltbridges {salt_data}
} -body {
    ::Interactions::Data::clear "all"
    list [::Interactions::Data::exists interactions] \
         [::Interactions::Data::exists hbonds] \
         [::Interactions::Data::exists saltbridges]
} -result {0 0 0}

# ---- Observer Pattern ----

test observer_notification {store triggers observer callback} -setup {
    reset_all
    set ::test_observer_called 0
    set ::test_observer_type ""
    proc test_observer {type data} {
        set ::test_observer_called 1
        set ::test_observer_type $type
    }
    ::Interactions::Data::add_observer test_observer
} -body {
    ::Interactions::Data::store interactions {test_data}
    list $::test_observer_called $::test_observer_type
} -cleanup {
    ::Interactions::Data::remove_observer test_observer
    rename test_observer ""
} -result {1 interactions}

test observer_multiple {Multiple observers all receive notification} -setup {
    reset_all
    set ::obs1_called 0
    set ::obs2_called 0
    proc obs1 {type data} { set ::obs1_called 1 }
    proc obs2 {type data} { set ::obs2_called 1 }
    ::Interactions::Data::add_observer obs1
    ::Interactions::Data::add_observer obs2
} -body {
    ::Interactions::Data::store interactions {test_data}
    list $::obs1_called $::obs2_called
} -cleanup {
    ::Interactions::Data::remove_observer obs1
    ::Interactions::Data::remove_observer obs2
    rename obs1 ""
    rename obs2 ""
} -result {1 1}

test observer_remove {Removed observer not called} -setup {
    reset_all
    set ::obs_called 0
    proc obs_test {type data} { set ::obs_called 1 }
    ::Interactions::Data::add_observer obs_test
    ::Interactions::Data::remove_observer obs_test
} -body {
    ::Interactions::Data::store interactions {test_data}
    set ::obs_called
} -cleanup {
    rename obs_test ""
} -result 0

test observer_no_duplicate {Same observer added twice only fires once} -setup {
    reset_all
    set ::obs_count 0
    proc obs_counter {type data} { incr ::obs_count }
    ::Interactions::Data::add_observer obs_counter
    ::Interactions::Data::add_observer obs_counter
} -body {
    ::Interactions::Data::store interactions {test_data}
    set ::obs_count
} -cleanup {
    ::Interactions::Data::remove_observer obs_counter
    rename obs_counter ""
} -result 1

test observer_error_handling {Observer error does not break other observers} -setup {
    reset_all
    set ::good_obs_called 0
    proc bad_observer {type data} { error "I fail" }
    proc good_observer {type data} { set ::good_obs_called 1 }
    ::Interactions::Data::add_observer bad_observer
    ::Interactions::Data::add_observer good_observer
} -body {
    ::Interactions::Data::store interactions {test_data}
    set ::good_obs_called
} -cleanup {
    ::Interactions::Data::remove_observer bad_observer
    ::Interactions::Data::remove_observer good_observer
    rename bad_observer ""
    rename good_observer ""
} -result 1

# ---- Statistics ----

test statistics_empty {Statistics on empty data returns zeros} -setup {
    reset_all
} -body {
    set stats [::Interactions::Data::get_statistics]
    dict get $stats total_interactions
} -result 0

test statistics_counts {Statistics counts by type correctly} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
} -body {
    set stats [::Interactions::Data::get_statistics]
    list [dict get $stats total_interactions] \
         [dict get $stats hbonds] \
         [dict get $stats saltbridges] \
         [dict get $stats contacts]
} -result {6 2 2 2}

test statistics_avg_persistence {Average persistence calculated correctly} -setup {
    reset_all
    # 85 + 60 + 95 + 45 + 70 + 30 = 385 / 6 = 64.16667
    ::Interactions::Data::store interactions [make_sample_interactions]
} -body {
    set stats [::Interactions::Data::get_statistics]
    dict get $stats avg_persistence
} -result "64.2"

test get_counts {get_counts returns per-type counts from separate storage} -setup {
    reset_all
    ::Interactions::Data::store hbonds {a b c}
    ::Interactions::Data::store saltbridges {x y}
    ::Interactions::Data::store contacts {m}
} -body {
    ::Interactions::Data::get_counts
} -result {3 2 1}

# ---- Per-Molecule Caching ----

test cache_store_and_has {cache_results creates entry, has_cached detects it} -setup {
    reset_all
} -body {
    set data [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 9 statistics {}]
    ::Interactions::Data::cache_results 0 $data
    ::Interactions::Data::has_cached 0
} -result 1

test cache_has_uncached {has_cached returns 0 for uncached molecule} -setup {
    reset_all
} -body {
    ::Interactions::Data::has_cached 99
} -result 0

test cache_load_restores_data {load_from_cache restores stored data} -setup {
    reset_all
    set interactions [make_sample_interactions]
    set data [dict create \
        interactions $interactions hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {3 4 5} timeline_salt {1 1 1} timeline_contacts {2 3 2} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 2 statistics {frames_analyzed 3}]
    ::Interactions::Data::cache_results 0 $data
} -body {
    set loaded [::Interactions::Data::load_from_cache 0]
    set retrieved [::Interactions::Data::retrieve interactions]
    list $loaded [llength $retrieved]
} -result {1 6}

test cache_stale_config {load_from_cache returns 0 when config changed} -setup {
    reset_all
    set data [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 9 statistics {}]
    ::Interactions::Data::cache_results 0 $data
    # Change config so fingerprint differs
    ::Interactions::Config::setval hbondDist 9.9
} -body {
    ::Interactions::Data::load_from_cache 0
} -result 0

test cache_clear_specific {clear_cache removes specific molecule} -setup {
    reset_all
    set data [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 9 statistics {}]
    ::Interactions::Data::cache_results 0 $data
    ::Interactions::Data::cache_results 1 $data
} -body {
    ::Interactions::Data::clear_cache 0
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {0 1}

test cache_clear_all {clear_cache all removes everything} -setup {
    reset_all
    set data [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 9 statistics {}]
    ::Interactions::Data::cache_results 0 $data
    ::Interactions::Data::cache_results 1 $data
} -body {
    ::Interactions::Data::clear_cache
    list [::Interactions::Data::has_cached 0] [::Interactions::Data::has_cached 1]
} -result {0 0}

test cache_get_cached_molecules {get_cached_molecules lists cached molids} -setup {
    reset_all
    set data [dict create \
        interactions {} hbonds {} saltbridges {} contacts {} \
        timeline_hbonds {} timeline_salt {} timeline_contacts {} \
        frame_pairs_hbonds {} frame_pairs_salt {} frame_pairs_contacts {} \
        heatmap_data {} residues_a {} residues_b {} \
        resinfo_a {} resinfo_b {} \
        frame_start 0 frame_end 9 statistics {}]
    ::Interactions::Data::cache_results 0 $data
    ::Interactions::Data::cache_results 3 $data
} -body {
    ::Interactions::Data::get_cached_molecules
} -result {0 3}

# ---- Molecule ID ----

test current_molid {set and get current_molid} -setup {
    reset_all
} -body {
    ::Interactions::Data::set_current_molid 5
    ::Interactions::Data::get_current_molid
} -result 5

# ---- Heatmap Matrix Building ----

test heatmap_empty {Empty interactions -> zero matrix} -setup {
    reset_all
} -body {
    set res_a [list [dict create resid 1 chain A resname ALA]]
    set res_b [list [dict create resid 2 chain A resname VAL]]
    set matrix [::Interactions::Data::build_heatmap_matrix {} $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 0

test heatmap_single_pair {Single interaction populates correct cell} -setup {
    reset_all
} -body {
    set res_a [list \
        [dict create resid 10 chain A resname SER] \
        [dict create resid 15 chain A resname ASP]]
    set res_b [list \
        [dict create resid 25 chain A resname GLU] \
        [dict create resid 40 chain A resname LYS]]
    set interactions [list \
        [dict create residA 10 chainA A residB 25 chainB A persistence 80.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    # Row 0 (resid 10), Col 0 (resid 25) should be 80.0
    # Row 0 Col 1 and Row 1 should be 0
    list [lindex [lindex $matrix 0] 0] \
         [lindex [lindex $matrix 0] 1] \
         [lindex [lindex $matrix 1] 0] \
         [lindex [lindex $matrix 1] 1]
} -result {80.0 0 0 0}

test heatmap_symmetric_lookup {Reverse pair direction found via symmetric lookup} -setup {
    reset_all
} -body {
    # Interaction has A=25, B=10, but matrix has 10 in rows and 25 in cols
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain A resname GLU]]
    set interactions [list \
        [dict create residA 25 chainA A residB 10 chainB A persistence 50.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 50.0

test heatmap_dimensions {Matrix dimensions match residue counts} -setup {
    reset_all
} -body {
    set res_a [make_sample_residues_a]  ;# 5 residues
    set res_b [make_sample_residues_b]  ;# 6 residues
    set matrix [::Interactions::Data::build_heatmap_matrix {} $res_a $res_b]
    list [llength $matrix] [llength [lindex $matrix 0]]
} -result {5 6}

test heatmap_multiple_interactions {Multiple interactions accumulate} -setup {
    reset_all
} -body {
    set res_a [list [dict create resid 10 chain A resname SER]]
    set res_b [list [dict create resid 25 chain A resname GLU]]
    # Two interactions for same cell
    set interactions [list \
        [dict create residA 10 chainA A residB 25 chainB A persistence 30.0] \
        [dict create residA 10 chainA A residB 25 chainB A persistence 20.0]]
    set matrix [::Interactions::Data::build_heatmap_matrix $interactions $res_a $res_b]
    lindex [lindex $matrix 0] 0
} -result 50.0

# ---- Per-Frame Pair Lookup ----

test pairs_at_frame_combined {get_pairs_at_frame combines all types} -setup {
    reset_all
    ::Interactions::Data::store frame_pairs_hbonds [dict create 0 {hb1 hb2}]
    ::Interactions::Data::store frame_pairs_salt [dict create 0 {sb1}]
    ::Interactions::Data::store frame_pairs_contacts [dict create 0 {ct1 ct2 ct3}]
} -body {
    set pairs [::Interactions::Data::get_pairs_at_frame 0]
    llength $pairs
} -result 6

test pairs_at_frame_missing {get_pairs_at_frame with no data for frame returns empty} -setup {
    reset_all
    ::Interactions::Data::store frame_pairs_hbonds [dict create]
    ::Interactions::Data::store frame_pairs_salt [dict create]
    ::Interactions::Data::store frame_pairs_contacts [dict create]
} -body {
    llength [::Interactions::Data::get_pairs_at_frame 5]
} -result 0

# ---- Interaction Lookup by Key ----

test get_interaction_by_key_found {get_interaction_by_key returns matching interaction} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
} -body {
    set result [::Interactions::Data::get_interaction_by_key "A:10-A:25"]
    dict get $result resnameA
} -result "SER"

test get_interaction_by_key_not_found {get_interaction_by_key returns empty for missing key} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
} -body {
    ::Interactions::Data::get_interaction_by_key "NONEXISTENT"
} -result {}

# ---- Frame Range and Num Frames ----

test data_frame_range {get_frame_range returns stored values} -setup {
    reset_all
    ::Interactions::Data::store frame_start 5
    ::Interactions::Data::store frame_end 15
} -body {
    ::Interactions::Data::get_frame_range
} -result {5 15}

test data_num_frames {get_num_frames from statistics} -setup {
    reset_all
    ::Interactions::Data::store statistics [dict create frames_analyzed 42]
} -body {
    ::Interactions::Data::get_num_frames
} -result 42

test data_num_frames_empty {get_num_frames returns 0 when no statistics} -setup {
    reset_all
} -body {
    ::Interactions::Data::get_num_frames
} -result 0

# ---- Run all tests ----
cleanupTests

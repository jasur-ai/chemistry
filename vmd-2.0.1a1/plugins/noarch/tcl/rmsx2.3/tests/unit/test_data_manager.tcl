################################################################################
# Unit Tests: ::RMSDTK::Data
################################################################################

::TestHarness::suite "Data Manager"

# --- store + retrieve ---

::TestHarness::run_test "store + retrieve: rmsd roundtrip" {
    set data {1.0 2.0 3.0 4.0 5.0}
    ::RMSDTK::Data::store rmsd $data
    ::TestHarness::assert_equal $data [::RMSDTK::Data::retrieve rmsd]
}

::TestHarness::run_test "store + retrieve: rmsf roundtrip" {
    set data {0.5 1.2 0.8 2.1}
    ::RMSDTK::Data::store rmsf $data
    ::TestHarness::assert_equal $data [::RMSDTK::Data::retrieve rmsf]
}

::TestHarness::run_test "store + retrieve: nested data (wrmsd)" {
    set data {{0.1 0.2 0.3} {0.4 0.5 0.6}}
    ::RMSDTK::Data::store wrmsd $data
    ::TestHarness::assert_equal $data [::RMSDTK::Data::retrieve wrmsd]
}

::TestHarness::run_test "retrieve: nonexistent type returns empty" {
    ::TestHarness::assert_equal {} [::RMSDTK::Data::retrieve nonexistent_key_xyz]
}

# --- exists ---

::TestHarness::run_test "exists: true for stored data" {
    ::RMSDTK::Data::store rmsd {1.0 2.0 3.0}
    ::TestHarness::assert_true {[::RMSDTK::Data::exists rmsd]}
}

::TestHarness::run_test "exists: false for empty data" {
    ::RMSDTK::Data::store rmsd {}
    ::TestHarness::assert_false {[::RMSDTK::Data::exists rmsd]}
}

::TestHarness::run_test "exists: false for nonexistent type" {
    ::TestHarness::assert_false {[::RMSDTK::Data::exists completely_made_up_key]}
}

# --- clear ---

::TestHarness::run_test "clear: single type" {
    ::RMSDTK::Data::store rmsd {1.0 2.0}
    ::RMSDTK::Data::store rmsf {3.0 4.0}
    ::RMSDTK::Data::clear rmsd
    ::TestHarness::assert_equal {} [::RMSDTK::Data::retrieve rmsd]
    ::TestHarness::assert_equal {3.0 4.0} [::RMSDTK::Data::retrieve rmsf]
}

::TestHarness::run_test "clear all: clears everything" {
    ::RMSDTK::Data::store rmsd {1.0}
    ::RMSDTK::Data::store rmsf {2.0}
    ::RMSDTK::Data::store wrmsd {{3.0}}
    ::RMSDTK::Data::clear all
    ::TestHarness::assert_equal {} [::RMSDTK::Data::retrieve rmsd]
    ::TestHarness::assert_equal {} [::RMSDTK::Data::retrieve rmsf]
    ::TestHarness::assert_equal {} [::RMSDTK::Data::retrieve wrmsd]
}

# --- observer pattern ---

::TestHarness::run_test "observer: callback fires on store" {
    # Set up observer
    set ::_test_observer_fired 0
    set ::_test_observer_type ""
    set ::_test_observer_data ""

    proc ::_test_observer_cb {type data} {
        set ::_test_observer_fired 1
        set ::_test_observer_type $type
        set ::_test_observer_data $data
    }

    ::RMSDTK::Data::add_observer ::_test_observer_cb
    ::RMSDTK::Data::store rmsd {10.0 20.0}

    ::TestHarness::assert_true {$::_test_observer_fired}
    ::TestHarness::assert_equal "rmsd" $::_test_observer_type
    ::TestHarness::assert_equal {10.0 20.0} $::_test_observer_data

    # Cleanup: we can't easily remove observers, but the test is done
    rename ::_test_observer_cb ""
}

::TestHarness::run_test "observer: callback fires on clear" {
    set ::_test_clear_fired 0
    proc ::_test_clear_cb {type data} {
        if {$type eq "rmsd" && $data eq ""} {
            set ::_test_clear_fired 1
        }
    }
    ::RMSDTK::Data::add_observer ::_test_clear_cb
    ::RMSDTK::Data::store rmsd {1.0}
    ::RMSDTK::Data::clear rmsd
    ::TestHarness::assert_true {$::_test_clear_fired}
    rename ::_test_clear_cb ""
}

# --- get_statistics ---

::TestHarness::run_test "get_statistics: known rmsd data" {
    ::RMSDTK::Data::store rmsd {2 4 4 4 5 5 7 9}
    set stats [::RMSDTK::Data::get_statistics rmsd]

    ::TestHarness::assert_equal 8 [dict get $stats count]
    ::TestHarness::assert_near 2.0 [dict get $stats min] 1e-10
    ::TestHarness::assert_near 9.0 [dict get $stats max] 1e-10
    ::TestHarness::assert_near 5.0 [dict get $stats mean] 1e-10
    ::TestHarness::assert_near 2.0 [dict get $stats stddev] 1e-10
    # Median of {2,4,4,4,5,5,7,9} = (4+5)/2 = 4.5
    ::TestHarness::assert_near 4.5 [dict get $stats median] 1e-10
}

::TestHarness::run_test "get_statistics: empty data returns empty" {
    ::RMSDTK::Data::store rmsd {}
    set stats [::RMSDTK::Data::get_statistics rmsd]
    ::TestHarness::assert_equal {} $stats
}

::TestHarness::run_test "get_statistics: heatmap data (nested lists)" {
    ::RMSDTK::Data::store heatmap_data {{1.0 2.0 3.0} {4.0 5.0 6.0}}
    set stats [::RMSDTK::Data::get_statistics heatmap_data]

    ::TestHarness::assert_equal 6 [dict get $stats count]
    ::TestHarness::assert_near 1.0 [dict get $stats min] 1e-10
    ::TestHarness::assert_near 6.0 [dict get $stats max] 1e-10
    ::TestHarness::assert_near 3.5 [dict get $stats mean] 1e-10
}

# --- Per-molecule cache (wRMSD) ---

::TestHarness::run_test "cache_wrmsd + get_cached_wrmsd: roundtrip" {
    ::RMSDTK::Data::clear_wrmsd_cache
    set data {{0.1 0.2} {0.3 0.4}}
    set windows {W0 W1}
    set residues {1 2}
    set resinfo {{1 1 ALA A} {2 2 ALA A}}
    ::RMSDTK::Data::cache_wrmsd 0 $data $windows $residues $resinfo

    set cached [::RMSDTK::Data::get_cached_wrmsd 0]
    ::TestHarness::assert_equal $data [dict get $cached data]
    ::TestHarness::assert_equal $windows [dict get $cached windows]
    ::TestHarness::assert_equal $residues [dict get $cached residues]
}

::TestHarness::run_test "has_cached_wrmsd: true when cached" {
    ::TestHarness::assert_true {[::RMSDTK::Data::has_cached_wrmsd 0]}
}

::TestHarness::run_test "has_cached_wrmsd: false when not cached" {
    ::TestHarness::assert_false {[::RMSDTK::Data::has_cached_wrmsd 999]}
}

::TestHarness::run_test "clear_wrmsd_cache: single molecule" {
    ::RMSDTK::Data::cache_wrmsd 1 {{0.1}} {W0} {1} {{1 1 ALA A}}
    ::RMSDTK::Data::clear_wrmsd_cache 1
    ::TestHarness::assert_false {[::RMSDTK::Data::has_cached_wrmsd 1]}
    # Molecule 0 should still be cached
    ::TestHarness::assert_true {[::RMSDTK::Data::has_cached_wrmsd 0]}
}

::TestHarness::run_test "clear_wrmsd_cache: all" {
    ::RMSDTK::Data::clear_wrmsd_cache
    ::TestHarness::assert_false {[::RMSDTK::Data::has_cached_wrmsd 0]}
}

::TestHarness::run_test "get_wrmsd_cached_molecules: returns sorted list" {
    ::RMSDTK::Data::clear_wrmsd_cache
    ::RMSDTK::Data::cache_wrmsd 5 {{0.1}} {W0} {1} {{1 1 ALA A}}
    ::RMSDTK::Data::cache_wrmsd 2 {{0.2}} {W0} {1} {{1 1 ALA A}}
    ::RMSDTK::Data::cache_wrmsd 8 {{0.3}} {W0} {1} {{1 1 ALA A}}
    ::TestHarness::assert_equal {2 5 8} [::RMSDTK::Data::get_wrmsd_cached_molecules]
    ::RMSDTK::Data::clear_wrmsd_cache
}

# --- Per-molecule cache (Heatmap) ---

::TestHarness::run_test "cache_heatmap + has_cached_heatmap: roundtrip" {
    ::RMSDTK::Data::clear_heatmap_cache
    ::RMSDTK::Data::cache_heatmap 3 {{1.0 2.0}} {W0} {1 2} {{1 1 ALA A} {2 2 ALA A}}
    ::TestHarness::assert_true {[::RMSDTK::Data::has_cached_heatmap 3]}
    ::TestHarness::assert_false {[::RMSDTK::Data::has_cached_heatmap 99]}
    ::RMSDTK::Data::clear_heatmap_cache
}

# --- load_wrmsd_from_cache ---

::TestHarness::run_test "load_wrmsd_from_cache: populates active storage" {
    ::RMSDTK::Data::clear all
    ::RMSDTK::Data::clear_wrmsd_cache

    set data {{0.5 0.6 0.7} {0.8 0.9 1.0}}
    set windows {Win0 Win1}
    set residues {10 20 30}
    set resinfo {{10 10 ALA A} {20 20 ALA A} {30 30 ALA A}}
    ::RMSDTK::Data::cache_wrmsd 7 $data $windows $residues $resinfo

    ::RMSDTK::Data::load_wrmsd_from_cache 7

    ::TestHarness::assert_equal $data [::RMSDTK::Data::retrieve wrmsd]
    ::TestHarness::assert_equal $windows [::RMSDTK::Data::retrieve wrmsd_windows]
    ::TestHarness::assert_equal $residues [::RMSDTK::Data::retrieve residues]

    ::RMSDTK::Data::clear_wrmsd_cache
}

::TestHarness::run_test "load_wrmsd_from_cache: returns 0 for missing mol" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Data::load_wrmsd_from_cache 999]
}

# Clean up
::RMSDTK::Data::clear all
::RMSDTK::Data::clear_wrmsd_cache
::RMSDTK::Data::clear_heatmap_cache

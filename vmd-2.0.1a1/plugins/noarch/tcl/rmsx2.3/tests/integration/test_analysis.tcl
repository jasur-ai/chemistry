################################################################################
# Integration Tests: ::RMSDTK::Analysis
# Requires VMD with loaded molecules
################################################################################

::TestHarness::suite "Analysis"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all analysis tests" "VMD not available"
    return
}

# Helper: setup a fresh fixture
proc setup_fixture {} {
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid

    ::RMSDTK::Config::reset
    ::RMSDTK::Config::setval selectionText "all"
    ::RMSDTK::Config::setval activeSelection "all"
    ::RMSDTK::Config::setval trajectoryStart 0
    ::RMSDTK::Config::setval trajectoryEnd -1
    ::RMSDTK::Config::setval trajectoryStep 1
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Config::setval referenceFrameMode "frame"
    ::RMSDTK::Config::setval refFrame 0

    # Mock the Input::get_actual_ref_frame if needed
    if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] eq ""} {
        rename ::RMSDTK::Input::get_actual_ref_frame ::RMSDTK::Input::get_actual_ref_frame_orig
        proc ::RMSDTK::Input::get_actual_ref_frame {} {
            return [::RMSDTK::Config::get refFrame]
        }
    }

    return $molid
}

# ===== RMSD Tests =====

::TestHarness::run_test "calculate_rmsd: returns list of correct length" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsd]
    # 10 frames, step 1 => 10 values
    ::TestHarness::assert_length 10 $result
}

::TestHarness::run_test "calculate_rmsd: frame 0 RMSD is near zero" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsd]
    # After fitting, frame 0 vs frame 0 should be ~0
    ::TestHarness::assert_near 0.0 [lindex $result 0] 0.01
}

::TestHarness::run_test "calculate_rmsd: RMSD increases with frame number" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsd]
    # Due to our displacement pattern, later frames should have higher RMSD
    set first [lindex $result 1]
    set last [lindex $result end]
    ::TestHarness::assert_gt $last $first "Last frame RMSD should exceed early frame"
}

::TestHarness::run_test "calculate_rmsd: all values non-negative" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsd]
    ::TestHarness::assert_all_nonneg $result
}

::TestHarness::run_test "calculate_rmsd: stored in Data module" {
    setup_fixture
    ::RMSDTK::Analysis::calculate_rmsd
    set stored [::RMSDTK::Data::retrieve rmsd]
    ::TestHarness::assert_true {[llength $stored] > 0}
}

::TestHarness::run_test "calculate_rmsd: respects frame range" {
    setup_fixture
    ::RMSDTK::Config::setval trajectoryStart 2
    ::RMSDTK::Config::setval trajectoryEnd 7
    ::RMSDTK::Config::setval trajectoryStep 1
    set result [::RMSDTK::Analysis::calculate_rmsd]
    # Frames 2,3,4,5,6,7 => 6 values
    ::TestHarness::assert_length 6 $result
}

::TestHarness::run_test "calculate_rmsd: respects step" {
    setup_fixture
    ::RMSDTK::Config::setval trajectoryStep 2
    set result [::RMSDTK::Analysis::calculate_rmsd]
    # 10 frames, step 2 => frames 0,2,4,6,8 => 5 values
    ::TestHarness::assert_length 5 $result
}

# ===== RMSF Tests =====

::TestHarness::run_test "calculate_rmsf: returns per-residue values" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsf]
    # 3 residues => 3 values (per-residue mode)
    ::TestHarness::assert_length 3 $result
}

::TestHarness::run_test "calculate_rmsf: all values non-negative" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsf]
    ::TestHarness::assert_all_nonneg $result
}

::TestHarness::run_test "calculate_rmsf: residue 3 has highest RMSF" {
    setup_fixture
    set result [::RMSDTK::Analysis::calculate_rmsf]
    # Our fixture: res3 moves most, res1 is anchor
    set rmsf_res1 [lindex $result 0]
    set rmsf_res3 [lindex $result 2]
    ::TestHarness::assert_gt $rmsf_res3 $rmsf_res1 \
        "Residue 3 RMSF ($rmsf_res3) should exceed residue 1 ($rmsf_res1)"
}

::TestHarness::run_test "calculate_rmsf: stored in Data module" {
    setup_fixture
    ::RMSDTK::Analysis::calculate_rmsf
    set stored [::RMSDTK::Data::retrieve rmsf]
    ::TestHarness::assert_length 3 $stored
}

# ===== wRMSD Tests =====

::TestHarness::run_test "calculate_wrmsd: returns nested list" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_wrmsd]
    # 10 frames, step 3 => windows at 0,3,6 (lastFrame=7, i<=7) => 3 windows
    ::TestHarness::assert_true {[llength $result] >= 2} \
        "Expected at least 2 windows, got [llength $result]"
}

::TestHarness::run_test "calculate_wrmsd: each window has per-residue values" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_wrmsd]
    foreach window $result {
        ::TestHarness::assert_length 3 $window \
            "Each window should have 3 residue values"
    }
}

::TestHarness::run_test "calculate_wrmsd: all values non-negative" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_wrmsd]
    foreach window $result {
        ::TestHarness::assert_all_nonneg $window
    }
}

::TestHarness::run_test "calculate_wrmsd: stored in Data with windows" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_wrmsd
    set data [::RMSDTK::Data::retrieve wrmsd]
    set windows [::RMSDTK::Data::retrieve wrmsd_windows]
    ::TestHarness::assert_equal [llength $data] [llength $windows]
}

::TestHarness::run_test "calculate_wrmsd: window count with exact divisor" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 5
    set result [::RMSDTK::Analysis::calculate_wrmsd]
    # 10 frames, step 5 => lastFrame=5, windows at 0 and 5 => 2 windows
    ::TestHarness::assert_length 2 $result \
        "10 frames with step 5 should give 2 windows"
}

# ===== Heatmap Tests =====

::TestHarness::run_test "calculate_heatmap: returns data" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_heatmap]
    ::TestHarness::assert_true {[llength $result] >= 2}
}

::TestHarness::run_test "calculate_heatmap: same window count as wrmsd" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set wrmsd [::RMSDTK::Analysis::calculate_wrmsd]
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    set heatmap [::RMSDTK::Analysis::calculate_heatmap]
    ::TestHarness::assert_equal [llength $wrmsd] [llength $heatmap] \
        "wRMSD and heatmap should have same window count"
}

::TestHarness::run_test "calculate_heatmap: stored in Data module" {
    setup_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_heatmap
    set data [::RMSDTK::Data::retrieve heatmap_data]
    set windows [::RMSDTK::Data::retrieve heatmap_windows]
    ::TestHarness::assert_true {[llength $data] > 0}
    ::TestHarness::assert_equal [llength $data] [llength $windows]
}

# ===== Per-molecule analysis =====

::TestHarness::run_test "calculate_wrmsd_for_mol: works on specific molecule" {
    setup_fixture
    set molid [lindex [molinfo list] 0]
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_wrmsd_for_mol $molid]
    set data [dict get $result data]
    ::TestHarness::assert_true {[llength $data] >= 2}
}

::TestHarness::run_test "calculate_heatmap_for_mol: works on specific molecule" {
    setup_fixture
    set molid [lindex [molinfo list] 0]
    ::RMSDTK::Config::setval windowStep 3
    set result [::RMSDTK::Analysis::calculate_heatmap_for_mol $molid]
    set data [dict get $result data]
    ::TestHarness::assert_true {[llength $data] >= 2}
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset

# Restore original get_actual_ref_frame if we mocked it
if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] ne ""} {
    rename ::RMSDTK::Input::get_actual_ref_frame ""
    rename ::RMSDTK::Input::get_actual_ref_frame_orig ::RMSDTK::Input::get_actual_ref_frame
}

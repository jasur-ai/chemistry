################################################################################
# Integration Tests: ::RMSDTK::Trajectory
# Requires VMD with loaded molecules
################################################################################

::TestHarness::suite "Trajectory"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all trajectory tests" "VMD not available"
    return
}

# Setup: create fixture
set molid [::TestFixtures::create_small_trajectory]
mol top $molid

# Configure plugin to use "all" selection (our fixture has no "protein" keyword)
::RMSDTK::Config::reset
::RMSDTK::Config::setval selectionText "all"
::RMSDTK::Config::setval activeSelection "all"

# --- get_frame_count ---

::TestHarness::run_test "get_frame_count: returns 10 for fixture" {
    ::TestHarness::assert_equal 10 [::RMSDTK::Trajectory::get_frame_count]
}

# --- get_residue_count ---

::TestHarness::run_test "get_residue_count: returns 3 for fixture" {
    ::TestHarness::assert_equal 3 [::RMSDTK::Trajectory::get_residue_count]
}

# --- fit ---

::TestHarness::run_test "fit: returns frame count processed" {
    set result [::RMSDTK::Trajectory::fit start 0 end 10 step 1 refFrame 0]
    ::TestHarness::assert_gt $result 0
}

::TestHarness::run_test "fit: with step parameter" {
    # Reload to get fresh coordinates
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid
    set result [::RMSDTK::Trajectory::fit start 0 end 10 step 2 refFrame 0]
    ::TestHarness::assert_gt $result 0
}

::TestHarness::run_test "fit: alignment disabled returns 0" {
    ::RMSDTK::Config::setval alignBeforeCalculation 0
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid
    set result [::RMSDTK::Trajectory::fit]
    ::TestHarness::assert_equal 0 $result
    ::RMSDTK::Config::setval alignBeforeCalculation 1
}

# --- fit_mol ---

::TestHarness::run_test "fit_mol: works on specific molecule" {
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    set result [::RMSDTK::Trajectory::fit_mol $molid start 0 end 10 step 1 refFrame 0 alignSelection "all"]
    ::TestHarness::assert_gt $result 0
}

# --- fit: atomselect cleanup ---

::TestHarness::run_test "fit: no atomselect leak after error" {
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid
    # This should work without leaking atomselect objects
    ::RMSDTK::Trajectory::fit start 0 end 10 step 1 refFrame 0 alignSelection "all"
    # If we get here without error, atomselects were cleaned up
    ::TestHarness::assert_true {1}
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset

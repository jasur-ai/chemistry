################################################################################
# Integration Tests: ::RMSDTK::Validation
# Requires VMD with loaded molecules
################################################################################

::TestHarness::suite "Validation"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all validation tests" "VMD not available"
    return
}

# Setup
::TestHarness::cleanup_molecules
set molid [::TestFixtures::create_small_trajectory]
mol top $molid

::RMSDTK::Config::reset

# --- Selection validation ---

::TestHarness::run_test "validate: 'all' selection succeeds" {
    set sel [atomselect top "all"]
    set natoms [$sel num]
    $sel delete
    ::TestHarness::assert_equal 15 $natoms
}

::TestHarness::run_test "validate: empty selection detected" {
    # "chain Z" should select nothing in our fixture
    set sel [atomselect top "chain Z"]
    set natoms [$sel num]
    $sel delete
    ::TestHarness::assert_equal 0 $natoms
}

::TestHarness::run_test "validate: residue selection works" {
    set sel [atomselect top "resid 1"]
    set natoms [$sel num]
    $sel delete
    ::TestHarness::assert_equal 5 $natoms "Residue 1 should have 5 atoms"
}

::TestHarness::run_test "validate: name CA selection works" {
    set sel [atomselect top "name CA"]
    set natoms [$sel num]
    $sel delete
    ::TestHarness::assert_equal 3 $natoms "Should have 3 CA atoms"
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset

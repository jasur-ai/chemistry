################################################################################
# Integration Tests: ::RMSDTK::MultiAnalysis
# Requires VMD with 2+ loaded molecules
#
# NOTE: These tests require the MoleculeTable module to be initialized.
# Some tests may need to be run with the GUI active or with mocked
# MoleculeTable procs. We provide mocks for headless testing.
################################################################################

::TestHarness::suite "Multi-Molecule Analysis"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all multi-analysis tests" "VMD not available"
    return
}

# --- Mock MoleculeTable for headless testing ---
# These procs normally depend on the GUI treeview widget
namespace eval ::RMSDTK::MoleculeTable {
    if {[info commands ::RMSDTK::MoleculeTable::get_selected_molecules_real] eq ""} {
        # Only mock if not already initialized
        variable _mock_selected {}
        variable _mock_settings {}
        variable _mock_status {}

        # Mock: return pre-configured selected molecules
        proc get_selected_molecules {} {
            variable _mock_selected
            return $_mock_selected
        }

        # Mock: return trajectory settings
        proc get_trajectory_settings {molid} {
            variable _mock_settings
            if {[dict exists $_mock_settings $molid]} {
                return [dict get $_mock_settings $molid]
            }
            set nframes [molinfo $molid get numframes]
            return [list 0 [expr {$nframes - 1}] 1]
        }

        # Mock: status tracking
        proc set_status {molid status} {
            variable _mock_status
            dict set _mock_status $molid $status
        }

        proc clear_all_status {} {
            variable _mock_status {}
        }

        # Mock: colors
        proc get_molecule_color {molid} {
            return "#ff0000"
        }

        proc get_all_molecule_colors {} {
            return {}
        }

        # Mock: validation
        proc validate_selected_molecules {} {
            return {}
        }

        # Helper: configure mocks for testing
        proc _mock_setup {selected {settings {}}} {
            variable _mock_selected $selected
            variable _mock_settings $settings
            variable _mock_status {}
        }
    }
}

# Setup helper
proc setup_multi_fixture {} {
    ::TestHarness::cleanup_molecules

    set mol1 [::TestFixtures::create_small_trajectory]
    set mol2 [::TestFixtures::create_small_trajectory_variant]

    ::RMSDTK::Config::reset
    ::RMSDTK::Config::setval selectionText "all"
    ::RMSDTK::Config::setval activeSelection "all"
    ::RMSDTK::Config::setval useSeparateAlignmentSelection 0
    ::RMSDTK::Config::setval referenceMolecule "self"
    ::RMSDTK::Config::setval referenceFrameMode "frame"
    ::RMSDTK::Config::setval refFrame 0

    # Mock get_actual_ref_frame
    if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] eq ""} {
        catch {
            rename ::RMSDTK::Input::get_actual_ref_frame ::RMSDTK::Input::get_actual_ref_frame_orig
        }
        proc ::RMSDTK::Input::get_actual_ref_frame {} {
            return [::RMSDTK::Config::get refFrame]
        }
    }

    # Configure mock
    ::RMSDTK::MoleculeTable::_mock_setup [list $mol1 $mol2]

    return [list $mol1 $mol2]
}

# ===== Multi-RMSD Self Mode =====

::TestHarness::run_test "calculate_multi_rmsd: self mode returns results for both molecules" {
    lassign [setup_multi_fixture] mol1 mol2
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsd]
    ::TestHarness::assert_true {[dict exists $result $mol1]}
    ::TestHarness::assert_true {[dict exists $result $mol2]}
}

::TestHarness::run_test "calculate_multi_rmsd: each molecule has correct frame count" {
    lassign [setup_multi_fixture] mol1 mol2
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsd]
    set vals1 [dict get $result $mol1 values]
    set vals2 [dict get $result $mol2 values]
    ::TestHarness::assert_length 10 $vals1
    ::TestHarness::assert_length 10 $vals2
}

::TestHarness::run_test "calculate_multi_rmsd: all values non-negative" {
    lassign [setup_multi_fixture] mol1 mol2
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsd]
    ::TestHarness::assert_all_nonneg [dict get $result $mol1 values]
    ::TestHarness::assert_all_nonneg [dict get $result $mol2 values]
}

::TestHarness::run_test "calculate_multi_rmsd: stored in Data module" {
    lassign [setup_multi_fixture] mol1 mol2
    ::RMSDTK::MultiAnalysis::calculate_multi_rmsd
    ::TestHarness::assert_true {[::RMSDTK::MultiAnalysis::has_multi_rmsd]}
}

# ===== Multi-RMSD Reference Mode =====

::TestHarness::run_test "calculate_multi_rmsd: reference molecule mode" {
    lassign [setup_multi_fixture] mol1 mol2
    ::RMSDTK::Config::setval referenceMolecule $mol1
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsd]
    ::TestHarness::assert_true {[dict exists $result $mol1]}
    ::TestHarness::assert_true {[dict exists $result $mol2]}
    ::RMSDTK::Config::setval referenceMolecule "self"
}

# ===== Multi-RMSD Average Reference =====

::TestHarness::run_test "calculate_multi_rmsd: average ref restores frame 0" {
    lassign [setup_multi_fixture] mol1 mol2
    ::RMSDTK::Config::setval referenceMolecule $mol1

    # Save original frame 0 coordinates
    set sel [atomselect $mol1 "all" frame 0]
    set orig_coords [$sel get {x y z}]
    $sel delete

    # Use average reference mode (refFrame = -1)
    proc ::RMSDTK::Input::get_actual_ref_frame {} { return -1 }

    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsd]

    # Check frame 0 coordinates were restored
    set sel [atomselect $mol1 "all" frame 0]
    set after_coords [$sel get {x y z}]
    $sel delete

    # Compare first atom coordinates
    lassign [lindex $orig_coords 0] ox oy oz
    lassign [lindex $after_coords 0] ax ay az
    ::TestHarness::assert_near $ox $ax 0.001 "X coordinate not restored"
    ::TestHarness::assert_near $oy $ay 0.001 "Y coordinate not restored"
    ::TestHarness::assert_near $oz $az 0.001 "Z coordinate not restored"

    # Restore mock
    proc ::RMSDTK::Input::get_actual_ref_frame {} {
        return [::RMSDTK::Config::get refFrame]
    }
    ::RMSDTK::Config::setval referenceMolecule "self"
}

# ===== Multi-RMSF =====

::TestHarness::run_test "calculate_multi_rmsf: self mode returns per-residue values" {
    lassign [setup_multi_fixture] mol1 mol2
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsf]
    set vals1 [dict get $result $mol1 values]
    # 3 residues in our fixture
    ::TestHarness::assert_length 3 $vals1
}

::TestHarness::run_test "calculate_multi_rmsf: all values non-negative" {
    lassign [setup_multi_fixture] mol1 mol2
    set result [::RMSDTK::MultiAnalysis::calculate_multi_rmsf]
    ::TestHarness::assert_all_nonneg [dict get $result $mol1 values]
    ::TestHarness::assert_all_nonneg [dict get $result $mol2 values]
}

::TestHarness::run_test "calculate_multi_rmsf: stored in Data module" {
    lassign [setup_multi_fixture] mol1 mol2
    ::RMSDTK::MultiAnalysis::calculate_multi_rmsf
    ::TestHarness::assert_true {[::RMSDTK::MultiAnalysis::has_multi_rmsf]}
}

# ===== Utility =====

::TestHarness::run_test "clear_multi_results: clears all data" {
    lassign [setup_multi_fixture] mol1 mol2
    ::RMSDTK::MultiAnalysis::calculate_multi_rmsd
    ::RMSDTK::MultiAnalysis::clear_multi_results
    ::TestHarness::assert_false {[::RMSDTK::MultiAnalysis::has_multi_rmsd]}
    ::TestHarness::assert_false {[::RMSDTK::MultiAnalysis::has_multi_rmsf]}
}

::TestHarness::run_test "generate_frame_list: correct sequence" {
    set frames [::RMSDTK::MultiAnalysis::generate_frame_list 0 9 1]
    ::TestHarness::assert_length 10 $frames
    ::TestHarness::assert_equal 0 [lindex $frames 0]
    ::TestHarness::assert_equal 9 [lindex $frames end]
}

::TestHarness::run_test "generate_frame_list: with step" {
    set frames [::RMSDTK::MultiAnalysis::generate_frame_list 0 9 3]
    ::TestHarness::assert_equal {0 3 6 9} $frames
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset
if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] ne ""} {
    rename ::RMSDTK::Input::get_actual_ref_frame ""
    rename ::RMSDTK::Input::get_actual_ref_frame_orig ::RMSDTK::Input::get_actual_ref_frame
}

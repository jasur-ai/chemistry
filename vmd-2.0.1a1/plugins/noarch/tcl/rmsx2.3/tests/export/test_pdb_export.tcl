################################################################################
# Export Tests: ::RMSDTK::PDBExport
# Requires VMD with loaded molecules and computed RMSF data
################################################################################

::TestHarness::suite "PDB Export"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all PDB export tests" "VMD not available"
    return
}

# Setup
proc setup_pdb_fixture {} {
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid

    ::RMSDTK::Config::reset
    ::RMSDTK::Config::setval selectionText "all"
    ::RMSDTK::Config::setval activeSelection "all"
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

    # Calculate RMSF data
    ::RMSDTK::Analysis::calculate_rmsf
    ::RMSDTK::Data::update_residues

    return $molid
}

# ===== RMSF PDB Export =====

::TestHarness::run_test "export_rmsf_pdb: creates valid PDB file" {
    setup_pdb_fixture

    set tmpfile [::TestHarness::tempfile "rmsf_" ".pdb"]
    ::RMSDTK::PDBExport::export_rmsf_pdb $tmpfile

    ::TestHarness::assert_true {[file exists $tmpfile]}

    # Read and verify PDB content
    set fp [open $tmpfile r]
    set content [read $fp]
    close $fp

    # Should contain ATOM records
    ::TestHarness::assert_match "*ATOM*" $content

    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_rmsf_pdb: B-factor column has non-zero values" {
    setup_pdb_fixture

    set tmpfile [::TestHarness::tempfile "rmsf_bf_" ".pdb"]
    ::RMSDTK::PDBExport::export_rmsf_pdb $tmpfile

    set fp [open $tmpfile r]
    set lines [split [read $fp] "\n"]
    close $fp

    set found_nonzero 0
    foreach line $lines {
        if {[string range $line 0 3] eq "ATOM"} {
            # B-factor is columns 61-66 in PDB format
            set bfactor [string trim [string range $line 60 65]]
            if {$bfactor > 0.0} {
                set found_nonzero 1
                break
            }
        }
    }

    ::TestHarness::assert_true {$found_nonzero} \
        "Expected non-zero B-factors in exported PDB"

    ::TestHarness::cleanup_file $tmpfile
}

# ===== Statistics =====

::TestHarness::run_test "get_export_statistics: returns valid stats" {
    setup_pdb_fixture

    set stats [::RMSDTK::PDBExport::get_export_statistics]
    ::TestHarness::assert_true {[dict exists $stats min]}
    ::TestHarness::assert_true {[dict exists $stats max]}
    ::TestHarness::assert_true {[dict exists $stats mean]}
    ::TestHarness::assert_gte [dict get $stats max] [dict get $stats min]
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset
if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] ne ""} {
    rename ::RMSDTK::Input::get_actual_ref_frame ""
    rename ::RMSDTK::Input::get_actual_ref_frame_orig ::RMSDTK::Input::get_actual_ref_frame
}

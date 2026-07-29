################################################################################
# Export Tests: ::RMSDTK::Export::CSV
# Requires VMD with loaded molecules and computed data
################################################################################

::TestHarness::suite "CSV Export"

if {![::TestHarness::has_vmd]} {
    ::TestHarness::skip_test "all CSV export tests" "VMD not available"
    return
}

# Helper: read file content as lines
proc read_csv_lines {filename} {
    set fp [open $filename r]
    set content [read $fp]
    close $fp
    set lines [split [string trimright $content] "\n"]
    return $lines
}

# Setup
proc setup_export_fixture {} {
    ::TestHarness::cleanup_molecules
    set molid [::TestFixtures::create_small_trajectory]
    mol top $molid

    ::RMSDTK::Config::reset
    ::RMSDTK::Config::setval selectionText "all"
    ::RMSDTK::Config::setval activeSelection "all"
    ::RMSDTK::Config::setval refFrame 0
    ::RMSDTK::Config::setval windowStep 3

    # Mock get_actual_ref_frame
    if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] eq ""} {
        catch {
            rename ::RMSDTK::Input::get_actual_ref_frame ::RMSDTK::Input::get_actual_ref_frame_orig
        }
        proc ::RMSDTK::Input::get_actual_ref_frame {} {
            return [::RMSDTK::Config::get refFrame]
        }
    }

    return $molid
}

# ===== RMSD Export =====

::TestHarness::run_test "export_rmsd: creates file with correct header" {
    setup_export_fixture
    ::RMSDTK::Analysis::calculate_rmsd

    set tmpfile [::TestHarness::tempfile "rmsd_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    ::TestHarness::assert_match "*Frame*RMSD*" [lindex $lines 0]
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_rmsd: correct number of data rows" {
    setup_export_fixture
    ::RMSDTK::Analysis::calculate_rmsd

    set tmpfile [::TestHarness::tempfile "rmsd_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    # 1 header + 10 data rows
    ::TestHarness::assert_length 11 $lines
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_rmsd: data rows have 2 columns" {
    setup_export_fixture
    ::RMSDTK::Analysis::calculate_rmsd

    set tmpfile [::TestHarness::tempfile "rmsd_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    # Check a data row
    set fields [split [lindex $lines 1] ","]
    ::TestHarness::assert_length 2 $fields
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_rmsd: no data throws error" {
    ::RMSDTK::Data::clear rmsd
    ::TestHarness::assert_error {
        ::RMSDTK::Export::CSV::export_rmsd "/dev/null"
    }
}

# ===== RMSF Export =====

::TestHarness::run_test "export_rmsf: creates file with residue header" {
    setup_export_fixture
    ::RMSDTK::Analysis::calculate_rmsf
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "rmsf_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsf $tmpfile

    set lines [read_csv_lines $tmpfile]
    ::TestHarness::assert_match "*Residue*RMSF*" [lindex $lines 0]
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_rmsf: correct number of data rows (3 residues)" {
    setup_export_fixture
    ::RMSDTK::Analysis::calculate_rmsf
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "rmsf_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsf $tmpfile

    set lines [read_csv_lines $tmpfile]
    # 1 header + 3 residue rows
    ::TestHarness::assert_length 4 $lines
    ::TestHarness::cleanup_file $tmpfile
}

# ===== RMSX Export =====

::TestHarness::run_test "export_wrmsd: creates matrix CSV" {
    setup_export_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_wrmsd
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "wrmsd_" ".csv"]
    ::RMSDTK::Export::CSV::export_wrmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    # Header should have "Residue" + window columns
    ::TestHarness::assert_match "Residue*" [lindex $lines 0]
    # Should have 3 residue data rows + 1 header
    ::TestHarness::assert_length 4 $lines
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_wrmsd: columns match window count" {
    setup_export_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_wrmsd
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "wrmsd_" ".csv"]
    ::RMSDTK::Export::CSV::export_wrmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    set header_fields [split [lindex $lines 0] ","]
    set windows [::RMSDTK::Data::retrieve wrmsd_windows]
    # header = "Residue" + N windows
    ::TestHarness::assert_equal [expr {1 + [llength $windows]}] [llength $header_fields]
    ::TestHarness::cleanup_file $tmpfile
}

# ===== Heatmap Export =====

::TestHarness::run_test "export_heatmap: creates file" {
    setup_export_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_heatmap
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "heatmap_" ".csv"]
    ::RMSDTK::Export::CSV::export_heatmap $tmpfile

    ::TestHarness::assert_true {[file exists $tmpfile]}
    set lines [read_csv_lines $tmpfile]
    ::TestHarness::assert_true {[llength $lines] > 1}
    ::TestHarness::cleanup_file $tmpfile
}

::TestHarness::run_test "export_heatmap: rows match window count" {
    setup_export_fixture
    ::RMSDTK::Config::setval windowStep 3
    ::RMSDTK::Analysis::calculate_heatmap
    ::RMSDTK::Data::update_residues

    set tmpfile [::TestHarness::tempfile "heatmap_" ".csv"]
    ::RMSDTK::Export::CSV::export_heatmap $tmpfile

    set lines [read_csv_lines $tmpfile]
    set windows [::RMSDTK::Data::retrieve heatmap_windows]
    # 1 header + N window rows
    ::TestHarness::assert_equal [expr {1 + [llength $windows]}] [llength $lines]
    ::TestHarness::cleanup_file $tmpfile
}

# ===== Decimal places =====

::TestHarness::run_test "export_rmsd: respects csvDecimalPlaces" {
    setup_export_fixture
    ::RMSDTK::Config::setval csvDecimalPlaces 2
    ::RMSDTK::Analysis::calculate_rmsd

    set tmpfile [::TestHarness::tempfile "rmsd_dp_" ".csv"]
    ::RMSDTK::Export::CSV::export_rmsd $tmpfile

    set lines [read_csv_lines $tmpfile]
    # Check a data row has 2 decimal places
    set fields [split [lindex $lines 2] ","]
    set value [lindex $fields 1]
    # Should match N.NN format
    ::TestHarness::assert_regexp {^\d+\.\d{2}$} $value \
        "Expected 2 decimal places, got: $value"

    ::TestHarness::cleanup_file $tmpfile
    ::RMSDTK::Config::reset
}

# Cleanup
::TestHarness::cleanup_molecules
::RMSDTK::Config::reset
if {[info commands ::RMSDTK::Input::get_actual_ref_frame_orig] ne ""} {
    rename ::RMSDTK::Input::get_actual_ref_frame ""
    rename ::RMSDTK::Input::get_actual_ref_frame_orig ::RMSDTK::Input::get_actual_ref_frame
}

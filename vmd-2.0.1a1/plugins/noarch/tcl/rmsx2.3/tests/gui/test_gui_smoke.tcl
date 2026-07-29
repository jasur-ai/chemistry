################################################################################
# GUI Smoke Tests
# Semi-automated tests that verify GUI components load without errors
#
# These tests are NOT run automatically by run_tests.tcl.
# Run manually from VMD console:
#   source /path/to/tests/gui/test_gui_smoke.tcl
#
# Prerequisites:
#   - VMD running with Tk
#   - At least one molecule loaded
################################################################################

# Source helpers if not already loaded
if {[namespace which -command ::TestHarness::run_test] eq ""} {
    set script_dir [file dirname [info script]]
    source [file join $script_dir .. test_helpers.tcl]
}

# Ensure plugin is loaded
if {[namespace which -command ::RMSDTK::show] eq ""} {
    set script_dir [file dirname [info script]]
    source [file join $script_dir .. .. rmsx.tcl]
}

::TestHarness::suite "GUI Smoke Tests"

if {![::TestHarness::has_tk]} {
    ::TestHarness::skip_test "all GUI tests" "Tk not available"
    return
}

# --- Window creation ---

::TestHarness::run_test "show: main window opens without error" {
    ::TestHarness::assert_no_error {
        ::RMSDTK::show
    }
}

::TestHarness::run_test "show: window widget exists" {
    set w [::RMSDTK::GUI::get_window]
    ::TestHarness::assert_true {[winfo exists $w]}
}

::TestHarness::run_test "show: notebook exists" {
    set nb [::RMSDTK::GUI::get_notebook]
    ::TestHarness::assert_true {[winfo exists $nb]}
}

::TestHarness::run_test "show: notebook has tabs" {
    set nb [::RMSDTK::GUI::get_notebook]
    set tabs [$nb tabs]
    ::TestHarness::assert_true {[llength $tabs] >= 4} \
        "Expected at least 4 tabs, got [llength $tabs]"
}

::TestHarness::run_test "show: panedwindow exists" {
    set pw [::RMSDTK::GUI::get_paned]
    ::TestHarness::assert_true {[winfo exists $pw]}
}

# --- Tab switching ---

::TestHarness::run_test "tabs: switching tabs does not error" {
    set nb [::RMSDTK::GUI::get_notebook]
    set tabs [$nb tabs]
    foreach tab $tabs {
        ::TestHarness::assert_no_error {
            $nb select $tab
            update idletasks
        }
    }
}

# --- StatusBar ---

::TestHarness::run_test "statusbar: exists" {
    ::TestHarness::assert_true {[::RMSDTK::StatusBar::exists]}
}

::TestHarness::run_test "statusbar: set idle status" {
    ::TestHarness::assert_no_error {
        ::RMSDTK::StatusBar::idle "Test idle message"
    }
}

::TestHarness::run_test "statusbar: set running status" {
    ::TestHarness::assert_no_error {
        ::RMSDTK::StatusBar::running "Test running"
    }
}

::TestHarness::run_test "statusbar: set error status" {
    ::TestHarness::assert_no_error {
        ::RMSDTK::StatusBar::error "Test error"
    }
    # Restore to idle
    ::RMSDTK::StatusBar::idle "Ready"
}

# --- Window close and reopen ---

::TestHarness::run_test "close + reopen: no errors" {
    ::RMSDTK::GUI::on_close
    ::TestHarness::assert_no_error {
        ::RMSDTK::show
    }
    set w [::RMSDTK::GUI::get_window]
    ::TestHarness::assert_true {[winfo exists $w]}
}

# --- Analysis (if molecule loaded) ---

if {[llength [molinfo list]] > 0} {
    ::TestHarness::run_test "run RMSD with loaded molecule" {
        ::RMSDTK::Config::setval activeSelection "all"
        ::TestHarness::assert_no_error {
            ::RMSDTK::Analysis::calculate_rmsd
        }
        set data [::RMSDTK::Data::retrieve rmsd]
        ::TestHarness::assert_true {[llength $data] > 0}
    }
} else {
    ::TestHarness::skip_test "analysis with molecule" "No molecules loaded"
}

# Print results
::TestHarness::report

puts "\nNote: For full GUI testing, manually verify:"
puts "  1. All tabs display correctly"
puts "  2. Plots render after analysis"
puts "  3. Export dialogs open"
puts "  4. Settings dialog applies changes"
puts "  5. Molecule table shows loaded molecules"

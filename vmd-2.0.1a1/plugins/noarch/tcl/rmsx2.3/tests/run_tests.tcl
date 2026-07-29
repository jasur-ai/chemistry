################################################################################
# RMSX Test Runner
#
# Usage from VMD console:
#   source /path/to/rmsx_v12/tests/run_tests.tcl
#
# Or run specific test suites:
#   source /path/to/rmsx_v12/tests/run_tests.tcl
#   ::TestRunner::run_unit_tests
#   ::TestRunner::run_integration_tests
#   ::TestRunner::run_export_tests
#   ::TestRunner::run_all
################################################################################

namespace eval ::TestRunner {
    # Resolve test_dir robustly: info script may return relative path
    variable test_dir [file normalize [file dirname [info script]]]
    variable plugin_dir [file dirname $test_dir]
    variable total_pass 0
    variable total_fail 0
    variable total_skip 0

    # Source the test harness
    proc init {} {
        variable test_dir
        variable plugin_dir

        # Load test helpers
        source [file join $test_dir test_helpers.tcl]
        ::TestHarness::set_fixture_dir [file join $test_dir fixtures]

        # Load the plugin (if not already loaded)
        if {[namespace which -command ::RMSDTK::show] eq ""} {
            source [file join $plugin_dir rmsx.tcl]
        }

        puts "RMSX Test Runner initialized"
        puts "  Plugin dir: $plugin_dir"
        puts "  Test dir:   $test_dir"
        puts "  VMD available: [::TestHarness::has_vmd]"
        puts "  Tk available:  [::TestHarness::has_tk]"
    }

    # Run a test file and accumulate results
    proc run_file {filepath} {
        variable total_pass
        variable total_fail
        variable total_skip

        ::TestHarness::reset

        if {[catch {source $filepath} err]} {
            puts "\nERROR sourcing $filepath: $err"
            incr total_fail
            return 0
        }

        set result [::TestHarness::report]

        incr total_pass $::TestHarness::pass_count
        incr total_fail $::TestHarness::fail_count
        incr total_skip $::TestHarness::skip_count

        return $result
    }

    # Run all unit tests (no VMD molecules required)
    proc run_unit_tests {} {
        variable test_dir

        puts "\n############################################"
        puts "  UNIT TESTS"
        puts "############################################"

        foreach testfile [lsort [glob -nocomplain [file join $test_dir unit test_*.tcl]]] {
            run_file $testfile
        }
    }

    # Run integration tests (require VMD with molecules)
    proc run_integration_tests {} {
        variable test_dir

        if {![::TestHarness::has_vmd]} {
            puts "\nSKIPPING integration tests - VMD not available"
            return
        }

        # Load fixture generator
        source [file join $test_dir fixtures create_fixtures.tcl]

        puts "\n############################################"
        puts "  INTEGRATION TESTS"
        puts "############################################"

        foreach testfile [lsort [glob -nocomplain [file join $test_dir integration test_*.tcl]]] {
            run_file $testfile
            # Clean up molecules between test files
            ::TestHarness::cleanup_molecules
        }
    }

    # Run export tests (require VMD + fixture data)
    proc run_export_tests {} {
        variable test_dir

        if {![::TestHarness::has_vmd]} {
            puts "\nSKIPPING export tests - VMD not available"
            return
        }

        source [file join $test_dir fixtures create_fixtures.tcl]

        puts "\n############################################"
        puts "  EXPORT TESTS"
        puts "############################################"

        foreach testfile [lsort [glob -nocomplain [file join $test_dir export test_*.tcl]]] {
            run_file $testfile
            ::TestHarness::cleanup_molecules
        }
    }

    # Run all tests
    proc run_all {} {
        variable total_pass 0
        variable total_fail 0
        variable total_skip 0

        puts "\n============================================"
        puts "  RMSX Plugin Test Suite"
        puts "  [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}]"
        puts "============================================"

        init

        run_unit_tests
        run_integration_tests
        run_export_tests

        puts "\n============================================"
        puts "  OVERALL RESULTS"
        puts "============================================"
        puts "  Total Passed:  $total_pass"
        puts "  Total Failed:  $total_fail"
        puts "  Total Skipped: $total_skip"
        puts "  Grand Total:   [expr {$total_pass + $total_fail + $total_skip}]"

        if {$total_fail == 0} {
            puts "\n  ALL TESTS PASSED"
        } else {
            puts "\n  $total_fail TEST(S) FAILED"
        }

        puts "============================================\n"

        return [expr {$total_fail == 0}]
    }
}

# Auto-run if sourced directly
::TestRunner::run_all

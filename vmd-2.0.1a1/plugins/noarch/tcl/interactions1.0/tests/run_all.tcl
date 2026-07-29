#!/usr/bin/env tclsh
################################################################################
# Master Test Runner
# Runs all unit and integration tests and reports results
#
# Usage: tclsh run_all.tcl [?pattern?] [?suite?]
#   pattern: optional glob to match specific test files (e.g. "test_config*")
#   suite:   "unit", "integration", or "all" (default: "all")
################################################################################

set test_dir [file dirname [info script]]

puts "============================================================"
puts "  Interactions v4 Plugin - Test Suite"
puts "============================================================"
puts ""

# Parse arguments
set pattern "test_*.tcl"
set suite "all"
if {[llength $argv] > 0} {
    set pattern [lindex $argv 0]
}
if {[llength $argv] > 1} {
    set suite [lindex $argv 1]
}

# Gather test files from requested directories
set test_files {}

if {$suite eq "all" || $suite eq "unit"} {
    set unit_files [lsort [glob -nocomplain [file join $test_dir unit $pattern]]]
    set test_files [concat $test_files $unit_files]
}
if {$suite eq "all" || $suite eq "integration"} {
    set integ_files [lsort [glob -nocomplain [file join $test_dir integration $pattern]]]
    set test_files [concat $test_files $integ_files]
}

if {[llength $test_files] == 0} {
    puts "No test files matching '$pattern' found (suite: $suite)"
    exit 1
}

puts "Found [llength $test_files] test file(s) (suite: $suite):"
foreach f $test_files {
    set dir [file tail [file dirname $f]]
    puts "  - $dir/[file tail $f]"
}
puts ""

# Run each test file in a separate interpreter for isolation
set total_passed 0
set total_failed 0
set failed_files {}

foreach test_file $test_files {
    set dir [file tail [file dirname $test_file]]
    set fname "$dir/[file tail $test_file]"
    puts "--- Running $fname ---"

    if {[catch {
        set result [exec [info nameofexecutable] $test_file 2>@1]
        puts $result

        # Parse pass/fail counts from tcltest output
        if {[regexp {Passed\s+(\d+)} $result -> p]} {
            incr total_passed $p
        }
        if {[regexp {Failed\s+(\d+)} $result -> f]} {
            incr total_failed $f
            if {$f > 0} {
                lappend failed_files $fname
            }
        }
    } err]} {
        puts $err
        if {[regexp {Passed\s+(\d+)} $err -> p]} {
            incr total_passed $p
        }
        if {[regexp {Failed\s+(\d+)} $err -> f]} {
            incr total_failed $f
        }
        if {[string match "*FAILED*" $err]} {
            lappend failed_files $fname
        }
    }

    puts ""
}

puts "============================================================"
puts "  Test Summary"
puts "============================================================"
puts "  Total passed:  $total_passed"
puts "  Total failed:  $total_failed"
puts "============================================================"

if {[llength $failed_files] > 0} {
    puts "\nFailed test files:"
    foreach f $failed_files {
        puts "  - $f"
    }
    exit 1
} else {
    puts "\nAll tests passed."
    exit 0
}

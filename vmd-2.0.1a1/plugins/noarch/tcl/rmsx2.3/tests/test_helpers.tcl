################################################################################
# Test Harness for RMSX Plugin
# Lightweight test framework for VMD's Tcl interpreter
################################################################################

namespace eval ::TestHarness {
    variable pass_count 0
    variable fail_count 0
    variable skip_count 0
    variable errors {}
    variable current_test ""
    variable test_suite ""
    variable verbose 1

    # Reset counters for a new test run
    proc reset {} {
        variable pass_count 0
        variable fail_count 0
        variable skip_count 0
        variable errors {}
    }

    # Set the current test suite name
    proc suite {name} {
        variable test_suite $name
        puts "\n========================================"
        puts "  Test Suite: $name"
        puts "========================================\n"
    }

    # Run a single test case
    proc run_test {name body} {
        variable pass_count
        variable fail_count
        variable errors
        variable current_test $name

        if {[catch {uplevel 1 $body} err]} {
            incr fail_count
            lappend errors [list $name $err]
            puts "  FAIL: $name"
            puts "        $err"
        } else {
            incr pass_count
            puts "  PASS: $name"
        }
    }

    # Skip a test (e.g., when VMD is not available)
    proc skip_test {name reason} {
        variable skip_count
        incr skip_count
        puts "  SKIP: $name ($reason)"
    }

    # Assert two values are equal
    proc assert_equal {expected actual {msg ""}} {
        if {$expected ne $actual} {
            if {$msg eq ""} {
                set msg "Expected '$expected', got '$actual'"
            }
            error $msg
        }
    }

    # Assert two numeric values are approximately equal
    proc assert_near {expected actual tolerance {msg ""}} {
        set diff [expr {abs($expected - $actual)}]
        if {$diff > $tolerance} {
            if {$msg eq ""} {
                set msg "Expected ~$expected (tol=$tolerance), got $actual (diff=$diff)"
            }
            error $msg
        }
    }

    # Assert condition is true
    proc assert_true {condition {msg ""}} {
        if {![uplevel 1 [list expr $condition]]} {
            if {$msg eq ""} {
                set msg "Assertion failed: $condition"
            }
            error $msg
        }
    }

    # Assert condition is false
    proc assert_false {condition {msg ""}} {
        if {[uplevel 1 [list expr $condition]]} {
            if {$msg eq ""} {
                set msg "Expected false: $condition"
            }
            error $msg
        }
    }

    # Assert that a script raises an error
    proc assert_error {script {msg ""}} {
        if {![catch {uplevel 1 $script} err]} {
            if {$msg eq ""} {
                set msg "Expected error but script succeeded"
            }
            error $msg
        }
    }

    # Assert that a script does NOT raise an error
    proc assert_no_error {script {msg ""}} {
        if {[catch {uplevel 1 $script} err]} {
            if {$msg eq ""} {
                set msg "Unexpected error: $err"
            }
            error $msg
        }
    }

    # Assert list length
    proc assert_length {expected_len list_val {msg ""}} {
        set actual_len [llength $list_val]
        if {$actual_len != $expected_len} {
            if {$msg eq ""} {
                set msg "Expected list length $expected_len, got $actual_len"
            }
            error $msg
        }
    }

    # Assert value is greater than threshold
    proc assert_gt {value threshold {msg ""}} {
        if {$value <= $threshold} {
            if {$msg eq ""} {
                set msg "Expected $value > $threshold"
            }
            error $msg
        }
    }

    # Assert value is greater than or equal to threshold
    proc assert_gte {value threshold {msg ""}} {
        if {$value < $threshold} {
            if {$msg eq ""} {
                set msg "Expected $value >= $threshold"
            }
            error $msg
        }
    }

    # Assert string matches glob pattern
    proc assert_match {pattern actual {msg ""}} {
        if {![string match $pattern $actual]} {
            if {$msg eq ""} {
                set msg "Expected match '$pattern', got '$actual'"
            }
            error $msg
        }
    }

    # Assert string matches regexp
    proc assert_regexp {pattern actual {msg ""}} {
        if {![regexp $pattern $actual]} {
            if {$msg eq ""} {
                set msg "Expected regexp '$pattern' to match '$actual'"
            }
            error $msg
        }
    }

    # Assert all values in a list are >= 0
    proc assert_all_nonneg {values {msg ""}} {
        set idx 0
        foreach v $values {
            if {$v < 0} {
                if {$msg eq ""} {
                    set msg "Value at index $idx is negative: $v"
                }
                error $msg
            }
            incr idx
        }
    }

    # Check if VMD commands are available
    proc has_vmd {} {
        return [expr {[info commands molinfo] ne ""}]
    }

    # Check if Tk is available
    proc has_tk {} {
        return [expr {![catch {package present Tk}]}]
    }

    # Set the base directory for fixtures (called by runner)
    proc set_fixture_dir {dir} {
        variable fixture_dir $dir
    }

    # Load a fixture molecule in VMD (returns molid)
    # Loads PDB and optionally adds frames from the fixture generator
    proc load_fixture {name} {
        if {![has_vmd]} {
            error "VMD not available - cannot load fixtures"
        }
        variable fixture_dir
        if {![info exists fixture_dir] || $fixture_dir eq ""} {
            error "fixture_dir not set - call set_fixture_dir first"
        }

        set pdb_file [file join $fixture_dir "${name}.pdb"]
        if {![file exists $pdb_file]} {
            error "Fixture not found: $pdb_file"
        }

        set molid [mol new $pdb_file waitfor all]
        return $molid
    }

    # Clean up all loaded molecules
    proc cleanup_molecules {} {
        if {![has_vmd]} return
        foreach mol [molinfo list] {
            mol delete $mol
        }
    }

    # Clean up a temporary file
    proc cleanup_file {filename} {
        catch {file delete $filename}
    }

    # Create a temporary filename
    proc tempfile {{prefix "test_"} {suffix ".tmp"}} {
        variable fixture_dir
        set tmpdir $fixture_dir
        set name "${prefix}[clock microseconds]${suffix}"
        return [file join $tmpdir $name]
    }

    # Print test results summary
    proc report {} {
        variable pass_count
        variable fail_count
        variable skip_count
        variable errors
        variable test_suite

        puts "\n========================================"
        puts "  Results: $test_suite"
        puts "========================================\n"
        puts "  Passed:  $pass_count"
        puts "  Failed:  $fail_count"
        puts "  Skipped: $skip_count"
        puts "  Total:   [expr {$pass_count + $fail_count + $skip_count}]"

        if {[llength $errors] > 0} {
            puts "\n  Failures:"
            foreach err $errors {
                lassign $err name msg
                puts "    - $name: $msg"
            }
        }

        puts "\n========================================\n"

        return [expr {$fail_count == 0}]
    }
}

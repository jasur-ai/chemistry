################################################################################
# Test Helpers
# Shared fixtures, assertion utilities, and test runner infrastructure
################################################################################

package require tcltest 2.0
namespace import ::tcltest::*

# Track test results for summary
variable _test_pass 0
variable _test_fail 0
variable _test_error 0

################################################################################
# Load mock VMD layer (must come before plugin source files)
################################################################################

# info script inside a sourced file returns the path to THIS file (test_helpers.tcl)
# test_helpers.tcl lives in tests/, so dirname gives us the tests/ directory
set _tests_dir [file normalize [file dirname [info script]]]
set _plugin_dir [file dirname $_tests_dir]

source [file join $_tests_dir mock_vmd.tcl]

################################################################################
# Load plugin modules under test
################################################################################

proc load_plugin_modules {} {
    variable _plugin_dir
    set plugin_dir $_plugin_dir

    # Suppress "module loaded" puts from source files
    rename puts _original_puts
    proc puts {args} {
        # Swallow "module loaded" messages during sourcing
        if {[llength $args] == 1 && [string match "*module loaded*" [lindex $args 0]]} {
            return
        }
        _original_puts {*}$args
    }

    # Load in dependency order
    source [file join $plugin_dir utils config.tcl]
    source [file join $plugin_dir utils timing.tcl]
    source [file join $plugin_dir core validation.tcl]
    source [file join $plugin_dir core data_manager.tcl]
    source [file join $plugin_dir visualization colormap.tcl]
    source [file join $plugin_dir core analysis.tcl]
    source [file join $plugin_dir export csv_export.tcl]

    # Restore puts
    rename puts {}
    rename _original_puts puts
}

################################################################################
# Assertion Helpers
################################################################################

proc assert_equal {expected actual {msg ""}} {
    if {$expected ne $actual} {
        if {$msg eq ""} {
            set msg "Expected '$expected' but got '$actual'"
        }
        error $msg
    }
}

proc assert_true {value {msg ""}} {
    if {!$value} {
        if {$msg eq ""} {
            set msg "Expected true but got '$value'"
        }
        error $msg
    }
}

proc assert_false {value {msg ""}} {
    if {$value} {
        if {$msg eq ""} {
            set msg "Expected false but got '$value'"
        }
        error $msg
    }
}

proc assert_approx {expected actual {tolerance 0.01} {msg ""}} {
    if {abs($expected - $actual) > $tolerance} {
        if {$msg eq ""} {
            set msg "Expected ~$expected but got $actual (tolerance $tolerance)"
        }
        error $msg
    }
}

proc assert_list_length {expected_len lst {msg ""}} {
    set actual [llength $lst]
    if {$actual != $expected_len} {
        if {$msg eq ""} {
            set msg "Expected list length $expected_len but got $actual"
        }
        error $msg
    }
}

proc assert_dict_has {d key {msg ""}} {
    if {![dict exists $d $key]} {
        if {$msg eq ""} {
            set msg "Expected dict to have key '$key'"
        }
        error $msg
    }
}

proc assert_match {pattern value {msg ""}} {
    if {![string match $pattern $value]} {
        if {$msg eq ""} {
            set msg "Expected '$value' to match pattern '$pattern'"
        }
        error $msg
    }
}

proc assert_error {script {msg ""}} {
    if {![catch {uplevel 1 $script} err]} {
        if {$msg eq ""} {
            set msg "Expected an error but got none"
        }
        error $msg
    }
}

################################################################################
# Test Fixtures
################################################################################

proc make_sample_interaction {type residA chainA resnameA residB chainB resnameB persistence} {
    return [dict create \
        type $type \
        residA $residA chainA $chainA resnameA $resnameA \
        residB $residB chainB $chainB resnameB $resnameB \
        persistence $persistence \
        key "${chainA}:${residA}-${chainB}:${residB}"]
}

proc make_sample_interactions {} {
    # Returns a typical set of interactions for testing
    set interactions {}
    lappend interactions [make_sample_interaction hbond 10 A SER 25 A GLU 85.0]
    lappend interactions [make_sample_interaction hbond 12 A ASN 30 B THR 60.0]
    lappend interactions [make_sample_interaction salt 15 A ASP 40 A LYS 95.0]
    lappend interactions [make_sample_interaction salt 20 A GLU 50 B ARG 45.0]
    lappend interactions [make_sample_interaction contact 5 A ALA 35 A VAL 70.0]
    lappend interactions [make_sample_interaction contact 8 A LEU 42 B ILE 30.0]
    return $interactions
}

proc make_sample_residues_a {} {
    return [list \
        [dict create resid 5 chain A resname ALA] \
        [dict create resid 10 chain A resname SER] \
        [dict create resid 12 chain A resname ASN] \
        [dict create resid 15 chain A resname ASP] \
        [dict create resid 20 chain A resname GLU]]
}

proc make_sample_residues_b {} {
    return [list \
        [dict create resid 25 chain A resname GLU] \
        [dict create resid 30 chain B resname THR] \
        [dict create resid 35 chain A resname VAL] \
        [dict create resid 40 chain A resname LYS] \
        [dict create resid 42 chain B resname ILE] \
        [dict create resid 50 chain B resname ARG]]
}

################################################################################
# Reset helpers
################################################################################

proc reset_config {} {
    ::Interactions::Config::reset_defaults
}

proc reset_data {} {
    ::Interactions::Data::clear "all"
}

proc reset_all {} {
    reset_config
    reset_data
    ::MockVMD::reset
}
